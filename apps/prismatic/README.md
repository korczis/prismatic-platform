# Prismatic - Application Integration Layer
## 📑 Navigation

- **[← Back to Apps](../README.md)** - All applications
- **[← Project Root](../../README.md)** - Project documentation
- **[Architecture Guide](../../CLAUDE.md)** - System architecture
- **[Knowledge Base](../../.claude/knowledge/README.md)** - Knowledge repository



The main application integration layer for the Prismatic Storage system. This component serves as the primary entry point for Phoenix applications and provides high-level abstractions for common storage patterns.

## Overview

This application acts as the bridge between your Phoenix application and the Prismatic Storage ecosystem, providing:

- **Application-level APIs** - Phoenix-specific helpers and integrations
- **Configuration management** - Simplified setup for common use cases
- **Lifecycle management** - Application startup and supervision
- **Integration points** - Hooks for Phoenix contexts and schemas

## Features

- **Phoenix Integration** - Seamless integration with Phoenix applications
- **Simplified Configuration** - One-line setup for common storage patterns
- **Context Helpers** - Integration with Phoenix contexts and Ecto schemas
- **LiveView Support** - Real-time updates and streaming for LiveView
- **Telemetry Integration** - Built-in monitoring and metrics

## Installation

Add `prismatic` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic, "~> 0.1.0"}
  ]
end
```

## Configuration

### Basic Setup

```elixir
# config/config.exs
config :prismatic,
  adapters: [
    cache: {PrismaticStorageEts, []},
    database: {PrismaticStorageEcto, [repo: MyApp.Repo]}
  ],
  default_adapter: :cache
```

### Phoenix Integration

```elixir
# In your Phoenix application
defmodule MyAppWeb.Application do
  use Application

  def start(_type, _args) do
    children = [
      # ... other children
      Prismatic.Supervisor
    ]

    opts = [strategy: :one_for_one, name: MyAppWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

## Usage

### Phoenix Contexts

```elixir
defmodule MyApp.Accounts do
  import Prismatic.Context

  def get_user(id) do
    # Automatically checks cache, then database
    storage_get(["users", id], adapters: [:cache, :database])
  end

  def create_user(attrs) do
    with {:ok, user} <- validate_user(attrs) do
      # Stores in database and cache
      storage_put(["users", user.id], user, adapters: [:database, :cache])
    end
  end
end
```

### LiveView Integration

```elixir
defmodule MyAppWeb.DashboardLive do
  use MyAppWeb, :live_view
  import Prismatic.LiveView

  def mount(_params, _session, socket) do
    # Subscribe to storage events
    storage_subscribe([:users, :*], &handle_user_event/1)

    socket = assign(socket, users: list_users())
    {:ok, socket}
  end

  defp handle_user_event({:user_updated, user}) do
    # Real-time updates from storage events
    send(self(), {:user_changed, user})
  end
end
```

### Ecto Schema Integration

```elixir
defmodule MyApp.Accounts.User do
  use Ecto.Schema
  use Prismatic.Schema

  schema "users" do
    field :name, :string
    field :email, :string

    timestamps()
  end

  # Automatic storage integration
  storage_config(
    cache_key: &"users:#{&1.id}",
    cache_ttl: :timer.hours(1),
    search_index: "users"
  )
end
```

## API Reference

### Configuration Helpers

```elixir
# Quick setup for common patterns
Prismatic.configure_for_phoenix(MyApp.Repo)
Prismatic.add_cache_layer(:ets)
Prismatic.add_search_index(:meilisearch, host: "localhost:7700")
```

### Storage Operations

```elixir
# High-level storage operations
Prismatic.store(key, value, options \\ [])
Prismatic.fetch(key, options \\ [])
Prismatic.remove(key, options \\ [])

# Batch operations
Prismatic.store_batch(items, options \\ [])
Prismatic.fetch_batch(keys, options \\ [])
```

### Event System

```elixir
# Subscribe to storage events
Prismatic.subscribe(pattern, callback)
Prismatic.unsubscribe(subscription)

# Emit custom events
Prismatic.broadcast(event_type, data)
```

## Phoenix Helpers

### Controller Helpers

```elixir
defmodule MyAppWeb.UserController do
  use MyAppWeb, :controller
  import Prismatic.Controller

  def show(conn, %{"id" => id}) do
    case fetch_cached("users:#{id}", fallback: &get_user_from_db/1) do
      {:ok, user} -> render(conn, "show.html", user: user)
      {:error, :not_found} -> send_resp(conn, 404, "Not found")
    end
  end
end
```

### Plug Integration

```elixir
defmodule MyAppWeb.CachePlug do
  import Plug.Conn
  import Prismatic.Plug

  def init(options), do: options

  def call(conn, _opts) do
    conn
    |> cache_response(ttl: :timer.minutes(5))
    |> enable_storage_headers()
  end
end
```

## Testing Support

### Test Helpers

```elixir
defmodule MyApp.StorageCase do
  use ExUnit.CaseTemplate
  import Prismatic.TestHelpers

  using do
    quote do
      import Prismatic.TestHelpers
      import MyApp.StorageCase
    end
  end

  setup do
    # Clean storage state between tests
    Prismatic.clear_all_adapters()
    :ok
  end
end
```

### Mock Adapters

```elixir
# Use in-memory adapters for testing
config :prismatic, :adapters,
  cache: {PrismaticStorageEts, [name: :test_cache]},
  database: {Prismatic.TestAdapter, []}
```

## Performance

### Caching Strategies

```elixir
# Automatic cache-aside pattern
Prismatic.configure_caching(
  strategy: :cache_aside,
  ttl: :timer.hours(1),
  invalidation: :write_through
)

# Cache warming
Prismatic.warm_cache("users:*", source: :database)
```

### Batch Processing

```elixir
# Efficient batch operations
Prismatic.batch_process(user_ids, fn batch ->
  users = MyApp.Repo.all(from u in User, where: u.id in ^batch)
  Prismatic.store_batch(Enum.map(users, &{"users:#{&1.id}", &1}))
end, batch_size: 100)
```

## Monitoring

### Telemetry Events

```elixir
# Application-level events
[:prismatic, :operation, :start]
[:prismatic, :operation, :stop]
[:prismatic, :cache, :hit]
[:prismatic, :cache, :miss]
[:prismatic, :batch, :processed]
```

### Health Checks

```elixir
# Health check endpoint for Phoenix
defmodule MyAppWeb.HealthController do
  use MyAppWeb, :controller

  def show(conn, _params) do
    case Prismatic.health_check() do
      {:ok, status} -> json(conn, status)
      {:error, _} -> send_resp(conn, 503, "Service Unavailable")
    end
  end
end
```

## Dependencies

- `prismatic_storage` - Core storage abstraction layer
- `phoenix` - Phoenix framework integration
- `ecto` - Database integration (optional)
- `telemetry` - Metrics and monitoring

## Links

- **[Main Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic_storage/CLAUDE.md)** - Core storage API
- **[Web Interface Documentation](../prismatic_web/CLAUDE.md)** - Phoenix web interface
- **[Core Traits Documentation](../prismatic_storage_core/CLAUDE.md)** - Foundation layer

---

_This application provides Phoenix-specific integrations and high-level abstractions for the Prismatic Storage ecosystem._
