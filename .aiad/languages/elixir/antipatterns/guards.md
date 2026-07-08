# Elixir Antipattern: Function Calls in Guards

**Severity**: MEDIUM ⚠️
**Category**: Correctness
**Detection**: Automated via `mix quality.guard_functions`

---

## ⚠️ The Problem

Elixir **only allows specific built-in functions (BIFs)** in guard clauses. Custom function calls (including library functions like `Decimal.*`) will cause **compilation failures**.

```elixir
# ❌ COMPILATION ERROR
def process(amount) when Decimal.positive?(amount) do
  # This will NOT compile!
  # Error: cannot invoke remote function Decimal.positive?/1 inside guards
  {:ok, amount}
end
```

---

## ✅ The Solutions

### Option 1: Move Logic to Function Body

```elixir
def process(amount) do
  if Decimal.positive?(amount) do
    {:ok, amount}
  else
    {:error, :invalid_amount}
  end
end
```

### Option 2: Pattern Matching (for Decimal)

```elixir
# Positive decimal has sign = 1
def process(%Decimal{sign: 1} = amount) do
  {:ok, amount}
end

# Negative decimal has sign = -1
def process(%Decimal{sign: -1}), do: {:error, :negative_amount}

# Zero has sign = 0
def process(%Decimal{sign: 0}), do: {:error, :zero_amount}
```

### Option 3: Multiple Function Clauses

```elixir
def process(amount) do
  do_process(amount, Decimal.positive?(amount))
end

defp do_process(amount, true), do: {:ok, amount}
defp do_process(_amount, false), do: {:error, :invalid_amount}
```

---

## ✅ Allowed Guard Functions (BIFs)

### Type Checks
- `is_atom/1`, `is_binary/1`, `is_bitstring/1`
- `is_boolean/1`, `is_float/1`, `is_function/1`, `is_function/2`
- `is_integer/1`, `is_list/1`, `is_map/1`
- `is_number/1`, `is_pid/1`, `is_port/1`, `is_reference/1`
- `is_tuple/1`

### Comparison
- `==`, `!=`, `===`, `!==`
- `>`, `>=`, `<`, `<=`

### Boolean
- `and`, `or`, `not`

### Arithmetic
- `+`, `-`, `*`, `/`
- `abs/1`, `div/2`, `rem/2`

### Bitwise
- `band/2`, `bor/2`, `bxor/2`, `bnot/1`
- `bsl/2`, `bsr/2`

### Data Access
- `elem/2`, `hd/1`, `tl/1`
- `length/1`, `map_size/1`, `tuple_size/1`
- `byte_size/1`, `bit_size/1`

### Other
- `node/0`, `node/1`, `self/0`

**Full List**: https://hexdocs.pm/elixir/patterns-and-guards.html#guards

---

## 🔍 Detection

**Compilation Error**:
```
** (CompileError) lib/my_module.ex:42:
cannot invoke remote function Decimal.positive?/1 inside guards
```

**Pre-commit Hook**:
```bash
# Warning for common violations
if git diff --cached | grep -E "when.*Decimal\.|when.*MyModule\."; then
  echo "⚠️  WARNING: Potential function call in guard"
  echo "Only BIFs are allowed in guards"
fi
```

**Mix Task**:
```bash
mix quality.guard_functions
```

---

## 📖 Examples

### ❌ Common Mistakes

```elixir
# String functions
def process(str) when String.length(str) > 10 do  # ❌ Compilation error
  # ...
end

# Enum functions
def process(list) when Enum.count(list) > 0 do  # ❌ Compilation error
  # ...
end

# Custom functions
def is_valid?(x), do: x > 0
def process(x) when is_valid?(x) do  # ❌ Compilation error
  # ...
end
```

### ✅ Correct Alternatives

```elixir
# String functions → use byte_size or pattern matching
def process(str) when byte_size(str) > 10 do  # ✅ byte_size is a BIF
  # ...
end

# Or move to function body
def process(str) do
  if String.length(str) > 10 do
    # ...
  end
end

# Enum functions → pattern matching or function body
def process([_h | _t]) do  # ✅ Non-empty list via pattern matching
  # ...
end

def process([]), do: {:error, :empty_list}

# Custom functions → inline or helper clauses
def process(x) when x > 0 do  # ✅ Use simple comparison
  # ...
end
```

---

## 🎓 Why Guards Are Limited

Guards must be:
1. **Pure** - No side effects
2. **Fast** - Must execute quickly
3. **Safe** - Cannot crash or raise exceptions
4. **Deterministic** - Same input → same output

The BEAM VM implements guards at a very low level for performance. Only built-in functions meet these requirements.

---

## 💡 Pattern Matching Power

Often, you don't need guards at all - pattern matching is more elegant:

```elixir
# Instead of guards
def process(user) when not is_nil(user.email) and user.active == true do
  send_email(user)
end

# Use pattern matching
def process(%{email: email, active: true}) when is_binary(email) do
  send_email(%{email: email})
end

def process(_), do: {:error, :invalid_user}
```

---

## 🔗 Related Resources

- [Elixir Guards Documentation](https://hexdocs.pm/elixir/patterns-and-guards.html#guards)
- [Pattern Matching Guide](../../../../sites/promo/content/glossary/pattern-matching.md)
- [Function Clauses Best Practices](../patterns/function-clauses.md)

---

**Enforcement Level**: COMPILATION ERROR
**Auto-Fix Available**: No (requires refactoring)
**Related Checks**: Compiler, `quality.guard_functions`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
