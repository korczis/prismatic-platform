# Elixir Best Practices

**Version**: 1.0.0
**Last Updated**: 2025-11-11
**Enforcement**: Automated via quality gates

---

## 🎯 Core Principles

### 1. Memory Safety First
- **NEVER** use `String.to_atom/1` in production code
- **ALWAYS** validate atoms against explicit whitelists
- **PREFER** `String.to_existing_atom/1` with try/rescue

### 2. Non-Blocking Operations
- **NEVER** use `Process.sleep/1` in `lib/` directories
- **ALWAYS** use `Process.send_after/3` for delays
- **PREFER** exponential backoff over fixed delays

### 3. Guard Function Purity
- **ONLY** use built-in guard functions (BIFs)
- **NEVER** call custom functions in guards
- **AVOID** Decimal.* calls in guard clauses

### 4. Code Quality
- **ZERO** compilation warnings tolerated
- **ALL** Credo strict mode checks must pass
- **COMPREHENSIVE** pattern matching over conditionals

### 5. Documentation & Testing
- **ALL** public functions need @doc
- **ALL** modules need @moduledoc
- **EVERY** function needs at least one test

---

## 📋 Quality Gates Checklist

Every code change must pass:

- [ ] `mix compile --warnings-as-errors --force`
- [ ] `MIX_ENV=test mix compile --warnings-as-errors`
- [ ] `MIX_ENV=prod mix compile --warnings-as-errors`
- [ ] `mix credo --strict`
- [ ] `mix quality.gates` (if available)
- [ ] `mix test`
- [ ] `mix format --check-formatted`

---

## 🏗️ Architecture Patterns

### GenServer Pattern

✅ **CORRECT**:
```elixir
defmodule MyApp.Worker do
  use GenServer

  @impl true
  def init(state) do
    {:ok, state}
  end

  @impl true
  def handle_call({:get, key}, _from, state) do
    {:reply, Map.get(state, key), state}
  end
end
```

### Supervision Tree

✅ **CORRECT**:
```elixir
defmodule MyApp.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {MyApp.Worker, name: MyApp.Worker},
      {Task.Supervisor, name: MyApp.TaskSupervisor}
    ]

    opts = [strategy: :one_for_one, name: MyApp.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### Pattern Matching

✅ **CORRECT**:
```elixir
def process(%{type: :user, data: data}) do
  handle_user(data)
end

def process(%{type: :admin, data: data}) do
  handle_admin(data)
end

def process(_), do: {:error, :unknown_type}
```

---

## ⚠️ Common Antipatterns

See [antipatterns/](./antipatterns/) for detailed examples:
- [Memory Safety](./antipatterns/atoms.md)
- [Timing Violations](./antipatterns/timing.md)
- [Guard Function Violations](./antipatterns/guards.md)
- [Poor Error Handling](./antipatterns/errors.md)
- [Inefficient Code](../../../sites/promo/content/glossary/performance.md)

---

## 🧪 Testing Standards

### Unit Tests

```elixir
defmodule MyApp.WorkerTest do
  use ExUnit.Case, async: true

  describe "get/2" do
    test "returns value for existing key" do
      {:ok, pid} = MyApp.Worker.start_link(%{foo: "bar"})
      assert MyApp.Worker.get(pid, :foo) == "bar"
    end

    test "returns nil for missing key" do
      {:ok, pid} = MyApp.Worker.start_link(%{})
      assert MyApp.Worker.get(pid, :foo) == nil
    end
  end
end
```

### Property Tests

```elixir
defmodule MyApp.PropertyTest do
  use ExUnit.Case
  use PropCheck

  property "string reverse is involutive" do
    forall s <- utf8() do
      s |> String.reverse() |> String.reverse() == s
    end
  end
end
```

---

## 📚 Documentation Standards

### Module Documentation

```elixir
defmodule MyApp.Calculator do
  @moduledoc """
  Provides mathematical operations.

  ## Examples

      iex> MyApp.Calculator.add(1, 2)
      3
  """
end
```

### Function Documentation

```elixir
@doc """
Adds two numbers together.

## Parameters

  - a: First number
  - b: Second number

## Returns

Sum of a and b

## Examples

    iex> add(1, 2)
    3

    iex> add(-1, 1)
    0
"""
@spec add(number(), number()) :: number()
def add(a, b), do: a + b
```

---

## 🚀 Performance Guidelines

### Prefer Streams for Large Collections

✅ **CORRECT**:
```elixir
File.stream!("large_file.txt")
|> Stream.map(&String.trim/1)
|> Stream.filter(&(&1 != ""))
|> Enum.to_list()
```

❌ **INCORRECT**:
```elixir
File.read!("large_file.txt")
|> String.split("\n")
|> Enum.map(&String.trim/1)
|> Enum.filter(&(&1 != ""))
```

### Use ETS for Shared State

✅ **CORRECT**:
```elixir
:ets.new(:my_cache, [:set, :public, :named_table])
:ets.insert(:my_cache, {"key", "value"})
:ets.lookup(:my_cache, "key")
```

### Batch Operations

✅ **CORRECT**:
```elixir
Repo.insert_all(User, user_data, timeout: :infinity)
```

❌ **INCORRECT**:
```elixir
Enum.each(user_data, fn data ->
  %User{} |> User.changeset(data) |> Repo.insert!()
end)
```

---

## 🔒 Security Best Practices

### Input Validation

```elixir
def process_input(input) when is_binary(input) do
  input
  |> String.trim()
  |> validate_format()
  |> sanitize()
end

defp validate_format(input) do
  if Regex.match?(~r/^[a-zA-Z0-9_]+$/, input) do
    {:ok, input}
  else
    {:error, :invalid_format}
  end
end
```

### SQL Injection Prevention

✅ **CORRECT**:
```elixir
from(u in User, where: u.email == ^email) |> Repo.all()
```

❌ **INCORRECT**:
```elixir
Repo.query("SELECT * FROM users WHERE email = '#{email}'")
```

---

## 📖 Further Reading

- [Elixir Style Guide](https://github.com/christopheradams/elixir_style_guide)
- [Credo Documentation](https://hexdocs.pm/credo/)
- [ExUnit Documentation](https://hexdocs.pm/ex_unit/)
- [Dialyzer Documentation](https://www.erlang.org/doc/man/dialyzer.html)

---

**Maintained by**: AIAD Language Standards Committee
**Enforcement**: Automated quality gates
**Updates**: Monthly review cycle

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
