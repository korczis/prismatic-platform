# Elixir Development Rules

**Trigger**: `apps/**/*.ex`, `apps/**/*.exs`
**Mode**: Always On

## OTP Patterns

### GenServer
```elixir
defmodule MyServer do
  use GenServer

  # Client API
  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  def get_state, do: GenServer.call(__MODULE__, :get_state)

  # Server callbacks
  @impl true
  def init(opts), do: {:ok, %{opts: opts}}

  @impl true
  def handle_call(:get_state, _from, state), do: {:reply, state, state}
end
```

### Supervisor
```elixir
defmodule MySupervisor do
  use Supervisor

  def start_link(init_arg), do: Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)

  @impl true
  def init(_init_arg) do
    children = [
      {MyWorker, []},
      {MyServer, []}
    ]
    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

## Best Practices

### Pattern Matching
```elixir
# Good
def handle({:ok, result}), do: process(result)
def handle({:error, reason}), do: log_error(reason)

# Bad
def handle(result) do
  case result do
    {:ok, r} -> process(r)
    {:error, e} -> log_error(e)
  end
end
```

### Memory Safety
- ALWAYS use `String.to_existing_atom/1`
- NEVER use `String.to_atom/1` with user input
- Prefer atoms for known values only

### Error Handling
```elixir
with {:ok, user} <- fetch_user(id),
     {:ok, profile} <- fetch_profile(user),
     {:ok, result} <- process(profile) do
  {:ok, result}
else
  {:error, :not_found} -> {:error, "User not found"}
  {:error, reason} -> {:error, reason}
end
```

## Type Specs
```elixir
@type user :: %{id: integer(), name: String.t()}
@spec fetch_user(integer()) :: {:ok, user()} | {:error, atom()}
def fetch_user(id) when is_integer(id), do: ...
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
