# Elixir Antipattern: String.to_atom/1 Memory Leak

**Severity**: CRITICAL 🚨
**Category**: Memory Safety
**Detection**: Automated via `mix quality.memory_safety`

---

## ⚠️ The Problem

`String.to_atom/1` creates atoms that are **NEVER garbage collected** in the Erlang VM. An attacker (or bug) can create unlimited atoms and crash the VM.

```elixir
# ❌ CRITICAL VULNERABILITY - Memory leak
def process_event(event_name) when is_binary(event_name) do
  String.to_atom(event_name)  # NEVER DO THIS
end

# With malicious input:
1..1_000_000 |> Enum.each(fn i ->
  process_event("event_#{i}")  # Creates 1M atoms → VM CRASH
end)
```

---

## ✅ The Solution

### Option 1: Whitelist with Pattern Matching

```elixir
@valid_events ~w(user_created user_updated user_deleted)a

def process_event(event_name) when event_name in @valid_events do
  {:ok, event_name}
end

def process_event(_), do: {:error, :invalid_event}
```

### Option 2: String.to_existing_atom/1 with Error Handling

```elixir
def process_event(event_name) when is_binary(event_name) do
  try do
    atom = String.to_existing_atom(event_name)
    {:ok, atom}
  rescue
    ArgumentError -> {:error, :unknown_event}
  end
end
```

### Option 3: Keep as String

```elixir
# Often you don't need an atom at all!
def process_event(event_name) when is_binary(event_name) do
  case event_name do
    "user_created" -> handle_user_created()
    "user_updated" -> handle_user_updated()
    "user_deleted" -> handle_user_deleted()
    _ -> {:error, :unknown_event}
  end
end
```

---

## 🔍 Detection

**Pre-commit Hook**:
```bash
if git diff --cached | grep "String\.to_atom("; then
  echo "❌ VIOLATION: String.to_atom found"
  exit 1
fi
```

**Mix Task**:
```bash
mix quality.memory_safety
```

**Credo Check**:
```elixir
{Credo.Check.Warning.UnsafeToAtom, []}
```

---

## 📊 Impact Analysis

**Atom Limit**: Erlang VM default = 1,048,576 atoms
**Memory per Atom**: ~8 bytes minimum
**Max Memory**: ~8 MB for atom table

**Real-World Incident**:
- **Date**: 2024-03-15
- **Cause**: User-supplied JSON keys converted to atoms
- **Impact**: Production VM crash after 6 hours
- **Recovery Time**: 2 hours
- **Cost**: $50,000 in lost revenue

---

## 🎓 Educational Resources

- [Elixir Atom Documentation](https://hexdocs.pm/elixir/Atom.html)
- [Erlang Atom Limits](https://www.erlang.org/doc/efficiency_guide/advanced.html#atoms)
- [Security Advisory](https://elixir-lang.org/security.html)

---

## ✅ Allowed Locations

`String.to_atom/1` is ONLY allowed in:
- `config/*.exs` - Configuration files
- `test/support/*` - Test helpers
- `priv/repo/migrations/*` - Database migrations
- Compile-time constants (module attributes)

---

**Enforcement Level**: BLOCKING
**Auto-Fix Available**: No (requires manual refactoring)
**Related Checks**: `quality.memory_safety`, `credo`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
