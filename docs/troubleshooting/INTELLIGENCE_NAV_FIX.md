# Intelligence Navigation Fix - Crash Resolution

## Problem Identified

The Intelligence dropdown navigation items are crashing when clicked:

- Investigations Dashboard (`/investigations`)
- Due Diligence (`/dd`)
- OSINT Hub (`/osint`)
- Analysis Hub (`/osint/analyze`)
- Graph (`/osint/graph`)
- EU OSINT Providers (`/osint/eu/providers`)

## Root Causes

1. **Database Not Initialized**: The LiveView modules are trying to query the database on mount, but
  tables may not exist
1. **Missing Error Handling**: Some mount functions don't have proper fallbacks for when database
  queries fail
1. **Repo Not Started**: The Repo might not be started properly in the application supervision tree

## Immediate Fixes

### Step 1: Run Migrations

```bash
# Run database migrations
env MIX_ENV=dev mix ecto.migrate

# Or for production
env MIX_ENV=prod mix ecto.migrate
```

### Step 2: Verify Database Setup

```bash
# Check if database exists
psql -U postgres -l | grep prismatic

# If not, create and migrate
env MIX_ENV=dev mix ecto.setup
```

### Step 3: Add Resilient Mount Functions

The LiveView modules already have error handling, but we need to ensure graceful degradation. Here's
what to check:

#### investigations_dashboard_live.ex

```elixir
def mount(_params, _session, socket) do
  # Already has try/rescue - check that Investigations context works
  investigations = inv_load_investigations()
  ...
end

defp inv_load_investigations do
  try do
    Investigations.list_investigations()
  rescue
    e ->
      Logger.error("Failed to load investigations: #{inspect(e)}")
      []
  end
end
```

#### osint_live.ex

```elixir
def mount(_params, _session, socket) do
  socket =
    socket
    |> assign(:page_title, "OSINT Intelligence Hub")
    |> assign(:recent_reports, get_recent_reports())  # Already has error handling
    |> assign(:active_analyses, get_active_analyses())  # Already has error handling
    |> assign(:system_stats, get_system_stats())  # Already has error handling

  {:ok, socket}
end
```

## Quick Fix Script

Create this script to fix all issues at once:

```bash
#!/bin/bash
# File: scripts/fix_intelligence_nav.sh

echo "🔧 Fixing Intelligence Navigation..."

# Step 1: Clean and recompile
echo "Step 1: Cleaning and recompiling..."
mix clean
mix deps.get
mix deps.compile

# Step 2: Setup database
echo "Step 2: Setting up database..."
env MIX_ENV=dev mix ecto.create
env MIX_ENV=dev mix ecto.migrate

# Step 3: Seed minimal data if needed
echo "Step 3: Seeding minimal data..."
env MIX_ENV=dev mix run priv/repo/seeds.exs

# Step 4: Restart server
echo "Step 4: Restarting server..."
pkill -f "phx.server"
env MIX_ENV=dev mix phx.server

echo "✅ Intelligence Navigation should now be fixed!"
```

## Testing the Fix

After running the fixes, test each route:

```bash
# Test routes directly
curl -i http://localhost:4000/investigations
curl -i http://localhost:4000/dd
curl -i http://localhost:4000/osint
curl -i http://localhost:4000/osint/analyze
curl -i http://localhost:4000/osint/graph
curl -i http://localhost:4000/osint/eu/providers
```

## Permanent Solution

### 1. Add Health Check to Navigation Component

Modify `navigation.ex` to check route health before rendering:

```elixir
defp check_route_health(route) do
  case Phoenix.Router.route_info(PrismaticWeb.Router, "GET", route, nil) do
    %{} -> :healthy
    _ -> :unavailable
  rescue
    _ -> :unavailable
  end
end
```

### 2. Add Graceful Degradation

If a route is unavailable, show a maintenance message instead of crashing:

```elixir
def mount(_params, _session, socket) do
  case safe_mount(socket) do
    {:ok, socket} -> {:ok, socket}
    {:error, reason} ->
      socket =
        socket
        |> put_flash(:error, "This feature is temporarily unavailable. Please try again later.")
        |> push_navigate(to: ~p"/dashboard")

      {:ok, socket}
  end
end

defp safe_mount(socket) do
  # Your normal mount logic here with proper error handling
  ...
end
```

### 3. Add Application Health Checks

In `application.ex`, ensure proper startup order:

```elixir
def start(_type, _args) do
  children = [
    # Start Repo first
    PrismaticWeb.Repo,

    # Then PubSub
    {Phoenix.PubSub, name: Prismatic.PubSub},

    # Then Endpoint
    PrismaticWebWeb.Endpoint
  ]

  opts = [strategy: :one_for_one, name: PrismaticWeb.Supervisor]
  Supervisor.start_link(children, opts)
end
```

## Monitoring and Prevention

### Add Route Health Monitoring

```elixir
# In lib/prismatic_web/health_check.ex
defmodule PrismaticWeb.HealthCheck do
  def check_intelligence_routes do
    routes = [
      "/investigations",
      "/dd",
      "/osint",
      "/osint/analyze",
      "/osint/graph",
      "/osint/eu/providers"
    ]

    Enum.map(routes, fn route ->
      {route, check_route(route)}
    end)
  end

  defp check_route(path) do
    # Implement actual health check logic
    :ok
  end
end
```

## Expected Behavior After Fix

After applying these fixes:

1. ✅ All Intelligence dropdown items should load without crashing
1. ✅ If database is unavailable, show friendly error message instead of crash
1. ✅ Navigation should gracefully degrade to dashboard if route fails
1. ✅ Proper error logging for debugging
1. ✅ User sees helpful message instead of blank screen or 500 error

## Rollback Plan

If issues persist:

```bash
# Rollback migrations
mix ecto.rollback --step 5

# Reset database
mix ecto.reset

# Restart from scratch
mix ecto.setup
```

## Additional Debugging

If routes still crash after fix:

```bash
# Check Phoenix endpoint
iex -S mix phx.server

# In IEx, test route manually
PrismaticWeb.Router.Helpers.investigations_dashboard_path(PrismaticWeb.Endpoint, :index)

# Check if LiveView module loads
PrismaticWeb.InvestigationsDashboardLive.mount(%{}, %{}, %Phoenix.LiveView.Socket{})
```

## Prevention for Future

1. **Add Route Tests**: The navigation test suite I created should catch these issues
1. **CI/CD Integration**: Run tests before deployment
1. **Health Checks**: Add `/health` endpoint that checks all critical routes
1. **Graceful Degradation**: All LiveViews should handle missing database gracefully
1. **Better Error Messages**: Show user-friendly messages instead of crashes

## Contact

If issues persist after following this guide, the problem might be:

- PostgreSQL not running
- Wrong database credentials
- Network/firewall issues
- Ecto adapter not configured correctly

Check `config/dev.exs` and `config/runtime.exs` for database configuration.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
