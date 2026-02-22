# ADR 001: Term Representation as Tagged Tuples

**Status**: Accepted
**Date**: 2025-11-17
**Deciders**: Architecture Team
**Technical Story**: Prolog Integration - Foundation

---

## Context

We need to represent Prolog terms (atoms, variables, compounds, lists, numbers) in Elixir in a way that is:
- Type-safe and pattern-matchable
- Efficient for unification
- Clear and maintainable
- Compatible with Elixir idioms

## Decision

We will represent Prolog terms using **tagged tuples**:

```elixir
@type atom_term :: {:atom, atom()}
@type variable :: {:var, String.t()}
@type number_term :: {:number, number()}
@type compound :: {:compound, atom(), [t()]}
@type list_term :: [t()]
```

### Examples

```elixir
# Atoms
{:atom, :tom}
{:atom, :parent}

# Variables
{:var, "X"}
{:var, "Person"}

# Numbers
{:number, 42}
{:number, 3.14}

# Compounds
{:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}

# Lists
[{:number, 1}, {:number, 2}, {:number, 3}]
```

## Rationale

### Considered Alternatives

#### Alternative 1: Maps

```elixir
%{type: :atom, value: :tom}
%{type: :variable, name: "X"}
```

**Pros**:
- More self-documenting
- Extensible (can add metadata)

**Cons**:
- Heavier memory footprint
- Slower pattern matching
- More verbose
- Unnecessary overhead for simple terms

#### Alternative 2: Bare Atoms/Strings

```elixir
:tom  # Atom
"X"   # Variable
{:parent, [:tom, :bob]}  # Compound
```

**Pros**:
- Minimal syntax
- Closer to Prolog

**Cons**:
- **No type distinction** - Cannot tell atom from variable
- Ambiguous: Is `:tom` an atom or a variable?
- Pattern matching becomes complex
- Type safety compromised

#### Alternative 3: Protocols

```elixir
defprotocol Term do
  def unify(term1, term2)
  def variables(term)
end

defmodule Atom do
  defstruct [:value]
end
```

**Pros**:
- Object-oriented approach
- Extensible via protocols

**Cons**:
- Over-engineered for our use case
- Slower than tuples
- More memory overhead
- Unnecessary abstraction

### Decision: Tagged Tuples

**Selected because**:

1. **Efficient Pattern Matching**
   ```elixir
   def unify({:var, name}, term) -> ...
   def unify({:atom, a1}, {:atom, a2}) -> ...
   def unify({:compound, f, args1}, {:compound, f, args2}) -> ...
   ```

2. **Type Safety at Compile Time**
   - Dialyzer can verify term structures
   - Pattern match failures caught early

3. **Minimal Memory Overhead**
   - Tuples are very efficient in BEAM
   - No unnecessary maps or structs

4. **Clear Semantics**
   - `{:atom, :tom}` is clearly an atom term
   - `{:var, "X"}` is clearly a variable
   - No ambiguity

5. **Elixir Idiomatic**
   - Tagged tuples are common in Elixir
   - Familiar pattern to Elixir developers
   - Works well with `case` and function heads

## Consequences

### Positive

- ✅ Excellent pattern matching performance
- ✅ Type-safe at compile time
- ✅ Minimal memory overhead
- ✅ Clear and unambiguous
- ✅ Dialyzer-friendly
- ✅ Fast unification

### Negative

- ❌ More verbose than bare atoms
- ❌ Requires conversion from/to user input
- ❌ Not as close to traditional Prolog syntax
- ❌ Extra wrapping/unwrapping needed

### Neutral

- Helper functions needed for term construction
- Normalization function required for mixed input
- Documentation must explain term format

## Implementation

### Term Construction Helpers

```elixir
defmodule PrismaticLogicProlog.Term do
  def atom(value) when is_atom(value), do: {:atom, value}
  def variable(name) when is_binary(name), do: {:var, name}
  def number(value) when is_number(value), do: {:number, value}
  def compound(functor, args) when is_atom(functor) and is_list(args) do
    {:compound, functor, args}
  end
end
```

### Normalization

```elixir
def normalize(:tom), do: {:atom, :tom}
def normalize(42), do: {:number, 42}
def normalize({:var, _} = v), do: v
def normalize({:atom, _} = a), do: a
# ... etc
```

## Related Decisions

- [ADR 002: Streaming Backtracking](002-streaming-backtracking.md)
- [ADR 003: ETS Backing Store](003-ets-backing-store.md)

## Notes

This decision was made early in the design phase and has proven robust throughout implementation. No changes anticipated.

---

**Last Updated**: 2025-11-17

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
