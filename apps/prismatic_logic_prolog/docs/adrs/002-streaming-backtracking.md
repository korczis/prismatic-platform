# ADR 002: Backtracking as Streaming

**Status**: Accepted
**Date**: 2025-11-17
**Deciders**: Architecture Team
**Technical Story**: Prolog Integration - Query Engine

---

## Context

Prolog's backtracking mechanism needs to be implemented in Elixir. The engine must:
- Generate multiple solutions to queries
- Support lazy evaluation (don't compute all solutions upfront)
- Allow control over solution generation
- Handle potentially infinite solution spaces
- Integrate well with Elixir idioms

## Decision

We will implement backtracking using **Elixir's Stream abstraction**:

```elixir
@spec query(knowledge_base(), term(), query_opts()) :: Stream.t()
```

Queries return streams of substitutions that are evaluated lazily.

## Rationale

### Considered Alternatives

#### Alternative 1: Eager List Generation

```elixir
@spec query(kb(), term()) :: {:ok, [substitution()]} | {:error, term()}

def query(kb, goal) do
  # Generate ALL solutions immediately
  solutions = generate_all_solutions(kb, goal)
  {:ok, solutions}
end
```

**Pros**:
- Simple API
- All solutions available immediately
- Easy to count solutions

**Cons**:
- **Memory exhaustion** with large solution sets
- **Wasted computation** if only first solution needed
- **No control** over solution generation
- Cannot handle infinite solution spaces
- Poor performance for large result sets

#### Alternative 2: Continuation-Passing Style

```elixir
def query(kb, goal, callback) do
  # Call callback for each solution
  find_solutions(kb, goal, fn solution ->
    callback.(solution)
  end)
end
```

**Pros**:
- Lazy evaluation
- Memory efficient

**Cons**:
- Complex API
- Not composable
- Hard to integrate with Elixir patterns
- Callback hell for complex queries

#### Alternative 3: GenServer Message Passing

```elixir
def query(kb, goal) do
  {:ok, query_pid} = QueryServer.start_link(kb, goal)
  # Client pulls solutions via messages
  QueryServer.next_solution(query_pid)
end
```

**Pros**:
- Lazy evaluation
- Good OTP integration

**Cons**:
- Process overhead for each query
- Complex state management
- Not composable with Enum/Stream
- Verbose API

### Decision: Streaming

**Selected because**:

1. **Lazy Evaluation**
   ```elixir
   stream = PrismaticLogicProlog.query(kb, goal)

   # Only compute first solution
   Enum.at(stream, 0)

   # Compute all solutions
   Enum.to_list(stream)
   ```

2. **Memory Efficiency**
   - Solutions generated on demand
   - No memory overhead for unconsumed solutions
   - Can handle infinite solution spaces with limits

3. **Composability**
   ```elixir
   stream
   |> Stream.filter(&valid?/1)
   |> Stream.map(&transform/1)
   |> Enum.take(10)
   ```

4. **Elixir Idiomatic**
   - Streams are fundamental to Elixir
   - Works with Enum module
   - Familiar to Elixir developers

5. **Control**
   ```elixir
   # Take only what you need
   stream |> Enum.take(5)

   # Process incrementally
   stream |> Stream.each(&process/1) |> Stream.run()
   ```

## Implementation

### Stream Construction

```elixir
def query(kb, goal, opts \\ []) do
  Stream.resource(
    fn -> init_query(kb, goal, opts) end,
    fn state ->
      case next_solution(state) do
        {:ok, solution, new_state} -> {[solution], new_state}
        :done -> {:halt, state}
      end
    end,
    fn state -> cleanup(state) end
  )
end
```

### Backtracking State

```elixir
defmodule QueryState do
  defstruct [
    :kb,
    :goals,           # Remaining goals
    :substitution,    # Current substitution
    :choice_points,   # Backtrack stack
    :depth,           # Current depth
    :solution_count   # Solutions found
  ]
end
```

### Choice Points

```elixir
defmodule ChoicePoint do
  defstruct [
    :goals,           # Goals to try
    :substitution,    # Substitution at this point
    :alternatives     # Alternative clauses
  ]
end
```

## Consequences

### Positive

- ✅ Memory efficient - lazy evaluation
- ✅ Composable with Enum/Stream
- ✅ Can handle infinite solution spaces
- ✅ Familiar to Elixir developers
- ✅ Allows fine-grained control
- ✅ Excellent performance for partial results

### Negative

- ❌ Stream overhead for simple queries
- ❌ Cannot easily count solutions without consuming stream
- ❌ State management in Stream.resource can be complex

### Neutral

- Need helper functions for common patterns:
  ```elixir
  def find_all(kb, goal), do: query(kb, goal) |> Enum.to_list()
  def find_first(kb, goal), do: query(kb, goal) |> Enum.at(0)
  def count(kb, goal), do: query(kb, goal) |> Enum.count()
  def exists?(kb, goal), do: query(kb, goal) |> Enum.any?()
  ```

## Examples

### Example 1: Lazy Evaluation

```elixir
# Only compute first solution
{:ok, first} = PrismaticLogicProlog.find_first(kb, goal)

# Don't compute all 10,000 solutions if you only need 10
PrismaticLogicProlog.query(kb, goal)
|> Enum.take(10)
```

### Example 2: Streaming Processing

```elixir
# Process solutions as they're generated
PrismaticLogicProlog.query(kb, goal)
|> Stream.each(&IO.inspect/1)
|> Stream.run()
```

### Example 3: Composition

```elixir
# Filter and transform solutions
PrismaticLogicProlog.query(kb, goal)
|> Stream.filter(fn %{"X" => x} -> valid?(x) end)
|> Stream.map(fn %{"X" => x} -> transform(x) end)
|> Enum.take(100)
```

## Performance Characteristics

| Operation | Time Complexity | Space Complexity |
|-----------|----------------|------------------|
| **First solution** | O(d × c) | O(d) |
| **All solutions** | O(s × d × c) | O(s) |
| **Limited solutions** | O(n × d × c) | O(n) |

Where:
- `d` = depth of search tree
- `c` = clauses per goal
- `s` = total solutions
- `n` = solution limit

## Related Decisions

- [ADR 001: Term Representation](001-term-representation.md)
- [ADR 004: First-Argument Indexing](004-first-argument-indexing.md)

## Notes

This decision has proven excellent in practice. The Stream abstraction aligns perfectly with Prolog's backtracking semantics while leveraging Elixir's strengths.

## Future Considerations

- Consider parallel stream generation for independent choice points
- Explore tabling/memoization for repeated subgoals
- Investigate persistent data structures for choice point stack

---

**Last Updated**: 2025-11-17

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
