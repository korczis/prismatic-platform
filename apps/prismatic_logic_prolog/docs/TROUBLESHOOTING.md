# Troubleshooting Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-17

---

## Table of Contents

1. [Query Issues](#query-issues)
2. [Performance Problems](#performance-problems)
3. [Memory Issues](#memory-issues)
4. [Compilation Errors](#compilation-errors)
5. [Runtime Errors](#runtime-errors)
6. [Debugging Techniques](#debugging-techniques)

---

## Query Issues

### Problem: Query Returns No Results

**Symptoms**: Query completes but returns empty list/stream.

**Common Causes**:

1. **Facts not asserted correctly**
   ```elixir
   # Check if facts exist
   stats = PrismaticLogicProlog.stats(kb)
   IO.inspect(stats.clause_count)  # Should be > 0
   ```

2. **Term structure mismatch**
   ```elixir
   # WRONG: Missing {:atom, ...} wrapper
   PrismaticLogicProlog.assert(kb, {:compound, :parent, [:tom, :bob]})

   # CORRECT: Properly wrapped
   PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
   ```

3. **Variable naming issues**
   ```elixir
   # Variables must be strings
   {:var, "X"}  # ✓ Correct
   {:var, :X}   # ✗ Wrong
   ```

**Solutions**:

```elixir
# 1. Verify facts exist
PrismaticLogicProlog.find_all(kb, {:compound, :parent, [{:var, "P"}, {:var, "C"}]})

# 2. Check term structure
term = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
IO.inspect(term, label: "Query term")

# 3. Test with simpler query
PrismaticLogicProlog.exists?(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
```

---

### Problem: Query Runs Forever

**Symptoms**: Query never completes, process hangs.

**Common Causes**:

1. **Infinite recursion**
   ```elixir
   # BAD: No base case
   PrismaticLogicProlog.assert_rule(
     kb,
     {:compound, :loop, [{:var, "X"}]},
     [{:compound, :loop, [{:var, "X"}]}]
   )
   ```

2. **Missing depth limit**
   ```elixir
   # BAD: No max_depth
   PrismaticLogicProlog.query(kb, recursive_goal)

   # GOOD: With limit
   PrismaticLogicProlog.query(kb, recursive_goal, max_depth: 100)
   ```

3. **Circular rules**
   ```elixir
   # path(X, Y) :- path(Y, X)  # Infinite loop
   ```

**Solutions**:

```elixir
# 1. Always use max_depth for recursive queries
stream = PrismaticLogicProlog.query(kb, goal, max_depth: 100, timeout: 5_000)

# 2. Add timeout
stream = PrismaticLogicProlog.query(kb, goal, timeout: 10_000)

# 3. Limit solutions
stream = PrismaticLogicProlog.query(kb, goal, limit: 1000)

# 4. Test with simpler version
# Remove recursive rules temporarily
```

---

### Problem: Incorrect Solutions

**Symptoms**: Query returns wrong or unexpected results.

**Common Causes**:

1. **Variable scoping**
   ```elixir
   # Variables in head must appear in body
   # BAD:
   PrismaticLogicProlog.assert_rule(
     kb,
     {:compound, :rule, [{:var, "X"}, {:var, "Z"}]},  # Z not in body
     [{:compound, :goal, [{:var, "X"}]}]
   )
   ```

2. **Goal ordering**
   ```elixir
   # Order matters in conjunction
   goals = [goal1, goal2, goal3]  # Try different orders
   ```

3. **Unintended unification**
   ```elixir
   # Using same variable name unintentionally
   {:compound, :rule, [{:var, "X"}, {:var, "X"}]}  # X must be same
   ```

**Solutions**:

```elixir
# 1. Add debug output
stream = PrismaticLogicProlog.query(kb, goal)

stream
|> Stream.each(fn solution ->
  IO.inspect(solution, label: "Solution")
end)
|> Enum.to_list()

# 2. Test individual goals
PrismaticLogicProlog.find_all(kb, goal1)
PrismaticLogicProlog.find_all(kb, goal2)

# 3. Check rule definitions
# Verify rule was asserted correctly
```

---

## Performance Problems

### Problem: Slow Queries

**Symptoms**: Queries take seconds or minutes to complete.

**Diagnostics**:

```elixir
# 1. Measure query time
{time, result} = :timer.tc(fn ->
  PrismaticLogicProlog.find_all(kb, goal)
end)

IO.puts("Query took #{time / 1000}ms")

# 2. Check clause count
stats = PrismaticLogicProlog.stats(kb)
IO.puts("Total clauses: #{stats.clause_count}")

# 3. Profile index usage
# Add logging to see if index is used
```

**Common Causes & Solutions**:

1. **Variable in first argument** (no indexing)
   ```elixir
   # SLOW: Cannot use index
   {:compound, :parent, [{:var, "P"}, {:atom, :bob}]}

   # FAST: Uses index
   {:compound, :child, [{:atom, :bob}, {:var, "P"}]}

   # Solution: Add inverse predicate or restructure
   ```

2. **Too many clauses scanned**
   ```elixir
   # Profile which goals are slow
   Enum.each([goal1, goal2, goal3], fn goal ->
     {time, _} = :timer.tc(fn ->
       PrismaticLogicProlog.find_all(kb, goal)
     end)
     IO.puts("Goal #{inspect(goal)}: #{time / 1000}ms")
   end)
   ```

3. **Poor goal ordering**
   ```elixir
   # BAD: Broad goal first
   [
     {:compound, :person, [{:var, "P"}]},      # 10,000 results
     {:compound, :age_over_65, [{:var, "P"}]}  # Filters to 500
   ]

   # GOOD: Restrictive goal first
   [
     {:compound, :age_over_65, [{:var, "P"}]}, # 500 results
     {:compound, :person, [{:var, "P"}]}       # Verifies
   ]
   ```

4. **Unbounded backtracking**
   ```elixir
   # SLOW: Generates all solutions
   PrismaticLogicProlog.find_all(kb, very_general_goal)

   # FAST: Limit solutions
   PrismaticLogicProlog.query(kb, goal, limit: 100) |> Enum.to_list()
   ```

**Optimization Checklist**:

- [ ] Use first-argument indexing (constant in first position)
- [ ] Order goals from most to least restrictive
- [ ] Set `max_depth` for recursive queries
- [ ] Use `limit` option for large result sets
- [ ] Consider caching frequent queries
- [ ] Profile to find bottlenecks

---

### Problem: Memory Exhaustion

**Symptoms**: Process crashes with out-of-memory error.

**Diagnostics**:

```elixir
# 1. Check memory usage
stats = PrismaticLogicProlog.stats(kb)
memory_mb = stats.memory_bytes / (1024 * 1024)
IO.puts("KB memory: #{Float.round(memory_mb, 2)} MB")

# 2. Monitor process memory
Process.info(kb, :memory)

# 3. Count clauses
IO.puts("Clause count: #{stats.clause_count}")
```

**Common Causes & Solutions**:

1. **Materializing huge result sets**
   ```elixir
   # BAD: Loads all into memory
   all_results = PrismaticLogicProlog.find_all(kb, very_general_goal)

   # GOOD: Stream processing
   PrismaticLogicProlog.query(kb, goal)
   |> Stream.take(1000)
   |> Stream.each(&process/1)
   |> Stream.run()
   ```

2. **Too many clauses**
   ```elixir
   # If > 1M clauses, consider:
   # - Splitting into multiple KBs
   # - Using external storage
   # - Periodic cleanup of old facts
   ```

3. **Circular references**
   ```elixir
   # Check for accidentally created circular structures
   # Use occurs check in unification (automatically enabled)
   ```

**Solutions**:

```elixir
# 1. Use streaming
stream = PrismaticLogicProlog.query(kb, goal)
|> Stream.take(10_000)

# 2. Clear unused clauses
PrismaticLogicProlog.retract(kb, old_fact)

# 3. Monitor memory
:timer.send_interval(60_000, self(), :check_memory)

# Handle memory checks
def handle_info(:check_memory, state) do
  stats = PrismaticLogicProlog.stats(state.kb)
  memory_mb = stats.memory_bytes / (1024 * 1024)

  if memory_mb > 100 do
    Logger.warn("High memory usage: #{memory_mb} MB")
  end

  {:noreply, state}
end
```

---

## Compilation Errors

### Problem: Type Specification Errors

**Error**: `@spec does not match function signature`

**Solution**:

```elixir
# Ensure function signature matches @spec
@spec query(knowledge_base(), term(), query_opts()) :: Stream.t()
def query(kb, goal, opts \\ []) do
  # Implementation
end
```

---

### Problem: Pattern Match Errors

**Error**: `no function clause matching`

**Common Causes**:

```elixir
# 1. Term structure mismatch
def process_term({:atom, value}), do: value
# process_term(:tom)  # ✗ Won't match

# 2. Missing clause
def handle({:type1, data}), do: process1(data)
# handle({:type2, data})  # ✗ No clause

# Add catch-all:
def handle(_), do: {:error, :unknown_type}
```

---

## Runtime Errors

### Problem: Process Crashes

**Error**: Knowledge base process crashes

**Diagnostics**:

```elixir
# 1. Check if process alive
Process.alive?(kb)

# 2. Check crash reason
{:EXIT, reason} = catch_exit(dangerous_operation(kb))
IO.inspect(reason)

# 3. Add supervision
{:ok, kb} = PrismaticLogicProlog.start_link(name: :my_kb)
# If crashes, supervisor will restart
```

**Solutions**:

```elixir
# 1. Add supervision
children = [
  {PrismaticLogicProlog, name: :my_kb}
]

Supervisor.start_link(children, strategy: :one_for_one)

# 2. Add error handling
try do
  PrismaticLogicProlog.query(kb, goal)
rescue
  e -> Logger.error("Query failed: #{inspect(e)}")
end

# 3. Use named KB for recovery
{:ok, kb} = PrismaticLogicProlog.start_link(name: :my_kb)
# Can always access via :my_kb
```

---

### Problem: Timeout Errors

**Error**: Query exceeds timeout

**Solutions**:

```elixir
# 1. Increase timeout
stream = PrismaticLogicProlog.query(kb, goal, timeout: 30_000)  # 30 seconds

# 2. Simplify query
# Break complex query into smaller parts

# 3. Optimize knowledge base
# Add indexing, reduce clauses

# 4. Add progress monitoring
stream = PrismaticLogicProlog.query(kb, goal)

stream
|> Stream.take_while(fn _ ->
  # Check if we should continue
  System.monotonic_time(:millisecond) - start_time < 10_000
end)
|> Enum.to_list()
```

---

## Debugging Techniques

### Technique 1: Trace Queries

```elixir
defmodule QueryTracer do
  def trace_query(kb, goal) do
    IO.puts("Querying: #{inspect(goal)}")

    stream = PrismaticLogicProlog.query(kb, goal)

    stream
    |> Stream.each(fn solution ->
      IO.puts("  Solution: #{inspect(solution)}")
    end)
    |> Enum.to_list()
  end
end
```

### Technique 2: Incremental Testing

```elixir
# 1. Start with empty KB
{:ok, kb} = PrismaticLogicProlog.start_link()

# 2. Add facts one by one
PrismaticLogicProlog.assert(kb, fact1)
test_query(kb)

PrismaticLogicProlog.assert(kb, fact2)
test_query(kb)

# 3. Add rules incrementally
PrismaticLogicProlog.assert_rule(kb, head, body)
test_query(kb)
```

### Technique 3: Simplify Goals

```elixir
# Complex goal not working?
complex_goal = [goal1, goal2, goal3, goal4]

# Test each individually
Enum.each([goal1, goal2, goal3, goal4], fn goal ->
  result = PrismaticLogicProlog.find_all(kb, goal)
  IO.puts("#{inspect(goal)}: #{length(result)} solutions")
end)

# Test pairs
PrismaticLogicProlog.query_all(kb, [goal1, goal2])
PrismaticLogicProlog.query_all(kb, [goal2, goal3])
```

### Technique 4: Use IEx

```elixir
# In IEx:
iex> {:ok, kb} = PrismaticLogicProlog.start_link()
iex> PrismaticLogicProlog.assert(kb, {:compound, :test, [{:atom, :foo}]})
iex> PrismaticLogicProlog.find_all(kb, {:compound, :test, [{:var, "X"}]})

# Inspect intermediate results
iex> stream = PrismaticLogicProlog.query(kb, goal)
iex> Enum.take(stream, 1)  # First solution only
```

---

## Getting Help

### Before Asking

1. **Check documentation**
   - [CLAUDE.md](../CLAUDE.md)
   - [API Reference](API_REFERENCE.md)
   - [Tutorials](tutorials/)

2. **Search issues**
   - Check GitHub issues
   - Search for similar problems

3. **Create minimal reproduction**
   ```elixir
   # Minimal example that shows the problem
   {:ok, kb} = PrismaticLogicProlog.start_link()
   # ... minimal facts/rules
   # ... problematic query
   ```

### Reporting Issues

Include:

1. **Elixir/OTP versions**
   ```bash
   elixir --version
   ```

2. **Code snippet**
   ```elixir
   # Minimal reproduction
   ```

3. **Expected vs actual behavior**
   - What you expected
   - What actually happened

4. **Error messages**
   ```
   Full stack trace
   ```

5. **Environment**
   - Development/Production
   - OS
   - Any custom configuration

---

**Last Updated**: 2025-11-17
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
