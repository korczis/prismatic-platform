# Umbrella App Isolation Setup Guide

**Version**: 1.0.0
**Last Updated**: 2026-01-31
**Authority**: Product Isolation Framework
**Purpose**: Step-by-step guide to set up isolated server mode for any umbrella app with Swagger

---

## Executive Summary

This guide documents the complete process to create a product-isolated server for any umbrella app in the Prismatic Platform. It covers all configuration, common pitfalls, and troubleshooting based on lessons learned from the Perimeter implementation.

**Key Principles**:
- ✅ Complete endpoint configuration (don't overwrite config)
- ✅ MCPSafe wrapper for ALL optional dependency calls
- ✅ Proper port binding and verification
- ✅ Swagger/OpenAPI integration
- ✅ Testing and verification at every step

---

## Table of Contents

1. [Quick Start - Running Perimeter Server](#quick-start---running-perimeter-server)
2. [Prerequisites](#prerequisites)
3. [Step-by-Step Setup](#step-by-step-setup)
4. [Common Pitfalls and Solutions](#common-pitfalls-and-solutions)
5. [Verification Checklist](#verification-checklist)
6. [Troubleshooting](#troubleshooting)
7. [Examples](#examples)

---

## Quick Start - Running Perimeter Server

**TL;DR**: How to start Perimeter in isolated mode (no MCP, no Sparkline, no Agents).

### Method 1: Using Mix Task (Recommended)

```bash
# Simple command - uses ProductIsolationHelper
mix perimeter.server
```

**What this does**:
- Sets `PRISMATIC_PRODUCT=perimeter`
- Sets `PORT=4001`
- Sets `PRISMATIC_MCP_DISABLED=1`
- Disables all other endpoints (Sparkline, AI Drift, etc.)
- Starts server on http://localhost:4001

### Method 2: Manual with Environment Variables

```bash
# Full control over all environment variables
env STANDALONE=true \
    PRISMATIC_PRODUCT=perimeter \
    PRISMATIC_MCP_DISABLED=1 \
    PORT=4001 \
    MIX_ENV=dev \
    mix phx.server
```

### Verification Steps

#### 1. Check Server Started

Look for these log lines:
```
[info] PRISMATIC_PRODUCT=perimeter (product isolation enabled)
[info] Enabling prismatic_perimeter_web endpoint on port 4001
[info] Starting Prismatic Perimeter Web on http://localhost:4001
[info] Running PrismaticPerimeterWeb.Endpoint with Bandit 1.6.1 at 127.0.0.1:4001 (http)
```

#### 2. Verify Port Binding

```bash
# Check port 4001 is listening
lsof -i :4001 | grep LISTEN
# Expected output:
# beam.smp [PID] ... TCP localhost:4001 (LISTEN)
```

#### 3. Test Health Endpoint

```bash
# Simple curl test
curl http://localhost:4001/api/perimeter/health

# Should return JSON health status
```

#### 4. Open Swagger UI

```bash
# Open in browser
open http://localhost:4001/api/perimeter/swagger

# Or manually visit:
# http://localhost:4001/api/perimeter/swagger
```

### Stopping the Server

```bash
# Ctrl+C in terminal (graceful shutdown)
# Or force kill all Phoenix servers:
pkill -9 -f "mix phx.server"
```

### Troubleshooting Quick Fixes

**Problem**: Port already in use
```bash
# Find and kill process on port 4001
lsof -ti :4001 | xargs kill -9

# Then restart
mix perimeter.server
```

**Problem**: Server crashes on startup
```bash
# Clean build cache (common issue)
mix clean
mix deps.get
mix compile --force

# Then restart
mix perimeter.server
```

**Problem**: Swagger UI shows "This site can't be reached"
```bash
# Verify server actually started
lsof -i :4001

# If nothing, check logs for errors
tail -100 /tmp/perimeter.log  # if using: mix perimeter.server 2>&1 | tee /tmp/perimeter.log
```

**Problem**: DuckDB file lock error
```bash
# Kill all beam processes
pkill -9 beam.smp

# Wait 2 seconds
sleep 2

# Restart
mix perimeter.server
```

### Expected Product Isolation Warnings

You SHOULD see these warnings (they're normal):
```
[info] Skipping Sparkline (product mode: perimeter)
[info] Skipping MCP Blackboard (product mode: perimeter)
[info] Skipping Prismatic Agents (product mode: perimeter)
```

These confirm isolation is working correctly.

### Quick Reference Card

| Task | Command |
|------|---------|
| **Start server** | `mix perimeter.server` |
| **Check port** | `lsof -i :4001 \| grep LISTEN` |
| **Test API** | `curl http://localhost:4001/api/perimeter/health` |
| **Open Swagger** | `open http://localhost:4001/api/perimeter/swagger` |
| **Stop server** | `Ctrl+C` or `pkill -9 -f "mix phx.server"` |
| **Clean restart** | `mix clean && mix perimeter.server` |

---

## Prerequisites

Before starting, ensure you have:

### 1. Existing Umbrella App Structure

```
apps/
├── your_app/
│   ├── lib/
│   │   └── your_app/
│   │       └── application.ex
│   ├── config/
│   │   └── dev.exs
│   └── mix.exs
└── your_app_web/
    ├── lib/
    │   └── your_app_web/
    │       ├── endpoint.ex
    │       └── router.ex
    ├── config/
    │   └── dev.exs
    └── mix.exs
```

### 2. Product Isolation Framework Components

Ensure these files exist:

- `lib/mix/tasks/helpers/product_isolation_helper.ex` - Centralized endpoint configuration
- `apps/prismatic_kernel/lib/prismatic_kernel/mcp_safe.ex` - MCPSafe wrapper for optional dependencies
- `apps/prismatic_kernel/lib/prismatic_kernel/product_gate.ex` - Product mode detection

### 3. Port Assignment

Choose an unused port for your product:

| Product | Port |
|---------|------|
| Perimeter | 4001 |
| AI Drift | 4002 |
| Sparkline | 4003 |
| **Your App** | **4004+** |

---

## Step-by-Step Setup

### Step 1: Create Mix Task for Isolated Server

Create `lib/mix/tasks/{your_product}.server.ex`:

```elixir
defmodule Mix.Tasks.YourProduct.Server do
  @shortdoc "Starts Your Product Web server in isolation (port 4004)"

  use Mix.Task

  @impl true
  def run(_args) do
    # Mark that product task is running (prevents misuse warning)
    System.put_env("_PRODUCT_TASK_RUNNING", "true")

    # Load helper
    Code.require_file("lib/mix/tasks/helpers/product_isolation_helper.ex")

    # Setup product environment (product atom, port)
    Mix.Tasks.Helpers.ProductIsolationHelper.setup_product_environment(:your_product, 4004)

    IO.puts("[info] Starting Your Product Web on http://localhost:4004")

    # Start Phoenix server
    Mix.Task.run("phx.server", [])

    # Keep task running
    :timer.sleep(:infinity)
  end
end
```

**Key Points**:
- Replace `:your_product` with your product atom (lowercase, underscores)
- Replace `4004` with your chosen port
- Replace `YourProduct` with your module name (PascalCase)

### Step 2: Update ProductIsolationHelper

Edit `lib/mix/tasks/helpers/product_isolation_helper.ex`:

#### 2a. Add Port Mapping

```elixir
defp get_port_for_product(product) do
  case product do
    :perimeter -> String.to_integer(System.get_env("PORT") || "4001")
    :ai_drift -> String.to_integer(System.get_env("PORT") || "4002")
    :sparkline -> String.to_integer(System.get_env("PORT") || "4003")
    :your_product -> String.to_integer(System.get_env("PORT") || "4004")  # ADD THIS
    _ -> 4000
  end
end
```

#### 2b. Add Endpoint to List

```elixir
def configure_endpoints_for_product(product) do
  port = get_port_for_product(product)

  endpoints = [
    {:sparkline, SparklineWeb.Endpoint},
    {:prismatic_web, PrismaticWeb.Endpoint},
    {:prismatic_hawkeye_web, PrismaticHawkeyeWeb.Endpoint},
    {:prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint},
    {:ai_drift_web, AiDriftWeb.Endpoint},
    {:your_app_web, YourAppWeb.Endpoint}  # ADD THIS
  ]

  # ... rest of function
end
```

#### 2c. Add Endpoint Start Rule

```elixir
defp should_endpoint_start?(:prismatic_perimeter_web, :perimeter), do: true
defp should_endpoint_start?(:ai_drift_web, :ai_drift), do: true
defp should_endpoint_start?(:sparkline, :sparkline), do: true
defp should_endpoint_start?(:your_app_web, :your_product), do: true  # ADD THIS
defp should_endpoint_start?(_, _), do: false
```

### Step 3: Configure Phoenix Endpoint

#### 3a. Create/Update `apps/your_app_web/config/dev.exs`

```elixir
import Config

config :your_app_web, YourAppWeb.Endpoint,
  # Bind to localhost on your assigned port
  http: [ip: {127, 0, 0, 1}, port: 4004],

  # Check origin = false for development
  check_origin: false,

  # Enable code reloader for development
  code_reloader: true,

  # Show debug errors
  debug_errors: true,

  # Dev secret key base (NOT for production)
  secret_key_base: "your_app_dev_secret_key_base_not_used_in_production",

  # No watchers needed for API-only
  watchers: []

# Configure logger
config :logger, :console, format: "[$level] $message\n"
```

#### 3b. Define Endpoint Module

Create/update `apps/your_app_web/lib/your_app_web/endpoint.ex`:

```elixir
defmodule YourAppWeb.Endpoint do
  @moduledoc """
  Phoenix Endpoint for Your App standalone web server.
  Serves Swagger UI and API endpoints.
  """

  use Phoenix.Endpoint, otp_app: :your_app_web

  # Session configuration
  @session_options [
    store: :cookie,
    key: "_your_app_key",
    signing_salt: "YOUR_APP_SALT",
    same_site: "Lax"
  ]

  # Serve static files (for Swagger UI)
  plug Plug.Static,
    at: "/",
    from: :your_app_web,
    gzip: false,
    only: ~w(assets fonts images favicon.ico robots.txt)

  # Code reloader in development
  if code_reloading? do
    plug Phoenix.CodeReloader
  end

  # Standard Phoenix plugs
  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  # Body parsers
  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Jason

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options

  # Router (defines routes)
  plug YourAppWeb.Router
end
```

#### 3c. Configure Router

Create/update `apps/your_app_web/lib/your_app_web/router.ex`:

```elixir
defmodule YourAppWeb.Router do
  use Phoenix.Router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api/your-app", YourAppWeb do
    pipe_through :api

    # Your API routes here
    get "/health", HealthController, :index
  end

  # Swagger UI route (if using OpenAPI)
  scope "/api/your-app" do
    pipe_through :browser

    get "/swagger", OpenApiSpex.Plug.SwaggerUI, path: "/api/your-app/openapi"
  end
end
```

### Step 4: Replace Unsafe Dependency Calls

**CRITICAL**: This is the most common source of crashes.

#### 4a. Find All Unsafe MCP Calls

```bash
# Search for direct MCP Blackboard calls
git grep "Prismatic\.MCP\.Blackboard\." apps/your_app/

# Search for aliased calls (IMPORTANT - catches hidden calls)
git grep "alias Prismatic\.MCP\.Blackboard" apps/your_app/
```

#### 4b. Replace with MCPSafe Wrapper

**BEFORE (UNSAFE)**:
```elixir
defmodule YourApp.SomeModule do
  # ❌ UNSAFE - Direct alias
  alias Prismatic.MCP.Blackboard

  def store_data(key, value) do
    # ❌ UNSAFE - Will crash when MCP disabled
    case Blackboard.put("frame_name", key, value) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
```

**AFTER (SAFE)**:
```elixir
defmodule YourApp.SomeModule do
  require Logger

  # ✅ SAFE - Use MCPSafe wrapper
  alias PrismaticKernel.MCPSafe

  def store_data(key, value) do
    # ✅ SAFE - Graceful degradation when MCP disabled
    case MCPSafe.blackboard_put("frame_name", key, value) do
      {:ok, _metadata} ->
        :ok

      {:error, :mcp_disabled} ->
        # MCP disabled - log and continue
        Logger.debug("MCP disabled - data not persisted", key: key)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

#### 4c. MCPSafe API Reference

Replace all direct MCP calls with MCPSafe equivalents:

| Unsafe Call | Safe Replacement | Graceful Error |
|-------------|------------------|----------------|
| `Blackboard.put(frame, key, value)` | `MCPSafe.blackboard_put(frame, key, value)` | `{:error, :mcp_disabled}` |
| `Blackboard.get(frame, key)` | `MCPSafe.blackboard_get(frame, key)` | `{:error, :mcp_disabled}` |
| `Blackboard.query(frame)` | `MCPSafe.blackboard_query(frame)` | `{:error, :mcp_disabled}` |
| `Blackboard.delete(frame, key)` | `MCPSafe.blackboard_delete(frame, key)` | `{:error, :mcp_disabled}` |
| `Blackboard.stats()` | `MCPSafe.blackboard_stats()` | `{:error, :mcp_disabled}` |
| `Blackboard.frame_stats(frame)` | `MCPSafe.blackboard_frame_stats(frame)` | `{:error, :mcp_disabled}` |

**Pattern for ALL MCPSafe calls**:
```elixir
case MCPSafe.some_operation(...) do
  {:ok, result} ->
    # Success - use result
    {:ok, result}

  {:error, :mcp_disabled} ->
    # Graceful degradation - MCP not available
    Logger.debug("MCP disabled - operation skipped")
    # Return success or fallback behavior
    :ok

  {:error, reason} ->
    # Real error - propagate
    {:error, reason}
end
```

### Step 5: Configure Swagger/OpenAPI

#### 5a. Add Dependencies to `apps/your_app_web/mix.exs`

```elixir
defp deps do
  [
    {:phoenix, "~> 1.7"},
    {:plug_cowboy, "~> 2.7"},
    {:jason, "~> 1.4"},

    # OpenAPI/Swagger
    {:open_api_spex, "~> 3.18"},

    # Your other dependencies
  ]
end
```

#### 5b. Create OpenAPI Specification

Create `apps/your_app_web/lib/your_app_web/api_spec.ex`:

```elixir
defmodule YourAppWeb.ApiSpec do
  @moduledoc """
  OpenAPI specification for Your App API.
  """

  alias OpenApiSpex.{Info, OpenApi, Paths, Server}

  def spec do
    %OpenApi{
      info: %Info{
        title: "Your App API",
        version: "1.0.0",
        description: "API for Your App product"
      },
      servers: [
        %Server{
          url: "http://localhost:4004",
          description: "Development server"
        }
      ],
      paths: %Paths{},  # Will be populated from controllers
      components: %{}
    }
    |> OpenApiSpex.resolve_schema_modules()
  end
end
```

#### 5c. Add Swagger UI Route

Already covered in Step 3c, but ensure your router has:

```elixir
scope "/api/your-app" do
  pipe_through :browser  # or :api depending on setup

  get "/swagger", OpenApiSpex.Plug.SwaggerUI,
    path: "/api/your-app/openapi",
    default_model_expand_depth: 3
end
```

#### 5d. Add OpenAPI Endpoint

```elixir
scope "/api/your-app" do
  pipe_through :api

  get "/openapi", OpenApiSpex.Plug.RenderSpec, []
end
```

### Step 6: Update Application Supervision Tree

Ensure `apps/your_app_web/lib/your_app_web/application.ex` properly handles product isolation:

```elixir
defmodule YourAppWeb.Application do
  use Application

  require Logger
  alias PrismaticKernel.ProductGate

  @impl true
  def start(_type, _args) do
    # Check if this app should start in current product mode
    should_start = ProductGate.should_app_start?(:your_app_web)

    if should_start do
      Logger.info("Starting YourAppWeb in product mode: #{ProductGate.current_product()}")
      start_supervised_tree()
    else
      Logger.info("Skipping YourAppWeb (product mode: #{ProductGate.current_product()})")
      Supervisor.start_link([], strategy: :one_for_one, name: YourAppWeb.Supervisor)
    end
  end

  defp start_supervised_tree do
    children = [
      # Start the Telemetry supervisor
      YourAppWeb.Telemetry,

      # Start the Endpoint (http/https)
      YourAppWeb.Endpoint,

      # Your other supervised processes
    ]

    opts = [strategy: :one_for_one, name: YourAppWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

---

## Common Pitfalls and Solutions

### Pitfall 1: Application.put_env Overwrites Config

**Problem**: Using `Application.put_env(app, endpoint, server: true)` completely replaces endpoint config, losing port and other settings.

**Bad Code**:
```elixir
# ❌ WRONG - Overwrites entire config
Application.put_env(:your_app_web, YourAppWeb.Endpoint, server: true)
```

**Good Code**:
```elixir
# ✅ CORRECT - Sets complete config with all required keys
Application.put_env(:your_app_web, YourAppWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4004],
  server: true,
  secret_key_base: "dev_secret_key_base_your_app",
  debug_errors: true,
  code_reloader: true
)
```

**Or merge with existing**:
```elixir
# ✅ CORRECT - Merge with existing config
existing_config = Application.get_env(:your_app_web, YourAppWeb.Endpoint, [])
updated_config = Keyword.put(existing_config, :server, false)
Application.put_env(:your_app_web, YourAppWeb.Endpoint, updated_config)
```

### Pitfall 2: Alias Hides Unsafe MCP Calls

**Problem**: Using `alias Prismatic.MCP.Blackboard` makes subsequent calls look safe but they crash when MCP disabled.

**Bad Code**:
```elixir
defmodule YourApp.Storage do
  # ❌ UNSAFE - All subsequent Blackboard.* calls will be unsafe
  alias Prismatic.MCP.Blackboard

  def save(key, value) do
    # ❌ Looks innocent but crashes when MCP disabled
    Blackboard.put("frame", key, value)
  end
end
```

**Good Code**:
```elixir
defmodule YourApp.Storage do
  # ✅ SAFE - Use MCPSafe wrapper
  alias PrismaticKernel.MCPSafe
  require Logger

  def save(key, value) do
    # ✅ Safe with graceful degradation
    case MCPSafe.blackboard_put("frame", key, value) do
      {:ok, _} -> :ok
      {:error, :mcp_disabled} ->
        Logger.debug("MCP disabled - not persisted")
        :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
```

**How to Find**:
```bash
# Search for both full path AND alias
git grep "Prismatic\.MCP\.Blackboard" apps/your_app/
git grep "alias.*Blackboard" apps/your_app/
```

### Pitfall 3: Port Not Specified in Endpoint Config

**Problem**: Endpoint starts but doesn't bind to port because config incomplete.

**Symptom**: Logs show `[info] Access YourAppWeb.Endpoint at http://localhost` (no port number)

**Solution**: Always include `:http` key with port in endpoint config:

```elixir
config :your_app_web, YourAppWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4004],  # ✅ REQUIRED
  server: true
```

### Pitfall 4: Missing Browser Pipeline for Swagger UI

**Problem**: Swagger UI route returns 404 or doesn't render.

**Solution**: Use `:browser` pipeline (not `:api`) for Swagger UI route:

```elixir
# ❌ WRONG - Swagger UI needs browser pipeline
scope "/api/your-app" do
  pipe_through :api
  get "/swagger", OpenApiSpex.Plug.SwaggerUI, path: "/api/your-app/openapi"
end

# ✅ CORRECT - Browser pipeline for HTML rendering
pipeline :browser do
  plug :accepts, ["html"]
  plug :fetch_session
  plug :fetch_flash
  plug :put_secure_browser_headers
end

scope "/api/your-app" do
  pipe_through :browser
  get "/swagger", OpenApiSpex.Plug.SwaggerUI, path: "/api/your-app/openapi"
end
```

### Pitfall 5: Forgetting to Update ProductIsolationHelper

**Problem**: Created mix task but endpoint doesn't start because helper doesn't know about your product.

**Solution**: Update ALL three sections in `product_isolation_helper.ex`:
1. Port mapping in `get_port_for_product/1`
2. Endpoint list in `configure_endpoints_for_product/1`
3. Start rule in `should_endpoint_start?/2`

### Pitfall 6: DuckDB or Other Resource Conflicts

**Problem**: Multiple beam processes trying to access same DuckDB file.

**Symptom**:
```
[error] Failed to open DuckDB: "Could not set lock on file..."
```

**Solution**:
```bash
# Kill all beam processes before starting
pkill -9 beam.smp

# Or configure separate DuckDB files per product
config :your_app, :duckdb_path, "priv/duckdb/your_app_#{Mix.env()}.db"
```

---

## Verification Checklist

Use this checklist after completing setup:

### ☐ Phase 1: Configuration Files

- [ ] Created `lib/mix/tasks/{product}.server.ex`
- [ ] Updated `lib/mix/tasks/helpers/product_isolation_helper.ex` (3 places)
- [ ] Created/updated `apps/{app}_web/config/dev.exs` with port
- [ ] Created/updated `apps/{app}_web/lib/{app}_web/endpoint.ex`
- [ ] Created/updated `apps/{app}_web/lib/{app}_web/router.ex`

### ☐ Phase 2: Dependency Safety

- [ ] Searched for unsafe MCP calls: `git grep "Prismatic\.MCP\.Blackboard"`
- [ ] Searched for alias usage: `git grep "alias.*Blackboard"`
- [ ] Replaced ALL unsafe calls with MCPSafe wrapper
- [ ] Added `:mcp_disabled` error handling for ALL MCPSafe calls
- [ ] Tested graceful degradation (MCP disabled scenario)

### ☐ Phase 3: Compilation

```bash
# Clean build to avoid cache issues
mix clean
mix deps.get
mix compile --warnings-as-errors

# Should show: Compiled successfully (0 warnings)
```

### ☐ Phase 4: Server Startup

```bash
# Start isolated server
env STANDALONE=true PRISMATIC_PRODUCT=your_product PRISMATIC_MCP_DISABLED=1 PORT=4004 MIX_ENV=dev mix your_product.server

# Should see:
# [info] PRISMATIC_PRODUCT=your_product (product isolation enabled)
# [info] Enabling your_app_web endpoint on port 4004
# [info] Starting Your Product Web on http://localhost:4004
```

### ☐ Phase 5: Port Binding

```bash
# In another terminal, verify port listening
lsof -i :4004 | grep LISTEN

# Should show:
# beam.smp [PID] ... TCP localhost:4004 (LISTEN)
```

### ☐ Phase 6: Health Check

```bash
# Test basic endpoint
curl http://localhost:4004/api/your-app/health

# Should return JSON health status
```

### ☐ Phase 7: Swagger UI

```bash
# Open in browser
open http://localhost:4004/api/your-app/swagger

# Should render Swagger UI interface
```

### ☐ Phase 8: Product Isolation Verification

Check server logs for these messages:

- [ ] `[info] Skipping Sparkline (product mode: your_product)`
- [ ] `[info] Skipping MCP Blackboard (product mode: your_product)`
- [ ] `[info] Skipping Prismatic Agents (product mode: your_product)`
- [ ] `[info] Enabling your_app_web endpoint on port 4004`

---

## Troubleshooting

### Issue 1: Server Crashes on Startup

**Symptom**:
```
** (EXIT) exited in: GenServer.call(Prismatic.MCP.Blackboard, ...)
** (EXIT) no process: the process is not alive
```

**Cause**: Unsafe MCP calls without MCPSafe wrapper

**Solution**:
1. Search for ALL MCP calls: `git grep "Prismatic\.MCP\.Blackboard" apps/your_app/`
2. Search for alias: `git grep "alias.*Blackboard" apps/your_app/`
3. Replace with MCPSafe wrapper pattern (see Step 4)

### Issue 2: Port Not Binding

**Symptom**: Server starts but `lsof -i :4004` shows nothing

**Cause**: Endpoint config missing `:http` key with port

**Solution**: Check `product_isolation_helper.ex` includes complete config:
```elixir
Application.put_env(app, endpoint,
  http: [ip: {127, 0, 0, 1}, port: port],  # ← Check this exists
  server: true,
  # ... other config
)
```

### Issue 3: Swagger UI 404

**Symptom**: `http://localhost:4004/api/your-app/swagger` returns 404

**Causes**:
1. Route not defined in router
2. Wrong pipeline (using `:api` instead of `:browser`)
3. OpenApiSpex not installed

**Solution**:
```elixir
# In router.ex
pipeline :browser do
  plug :accepts, ["html"]
  plug :fetch_session
end

scope "/api/your-app" do
  pipe_through :browser  # ← Must be browser, not api
  get "/swagger", OpenApiSpex.Plug.SwaggerUI, path: "/api/your-app/openapi"
end
```

### Issue 4: Endpoint Starts on Wrong Port

**Symptom**: Logs show `[info] Access YourAppWeb.Endpoint at http://localhost:4001` (wrong port)

**Cause**: `product_isolation_helper.ex` missing your product in port mapping

**Solution**: Add to `get_port_for_product/1`:
```elixir
def get_port_for_product(product) do
  case product do
    # ... existing products
    :your_product -> String.to_integer(System.get_env("PORT") || "4004")  # ← Add this
    _ -> 4000
  end
end
```

### Issue 5: Other Apps Still Starting

**Symptom**: Logs show Sparkline/MCP/Agents starting when they shouldn't

**Cause**: `should_endpoint_start?/2` missing your product rule

**Solution**: Add to `product_isolation_helper.ex`:
```elixir
defp should_endpoint_start?(:your_app_web, :your_product), do: true  # ← Add this
defp should_endpoint_start?(_, _), do: false
```

### Issue 6: DuckDB File Lock Errors

**Symptom**:
```
[error] Failed to open DuckDB: "Could not set lock on file..."
```

**Cause**: Multiple beam processes accessing same DuckDB file

**Solution**:
```bash
# Option 1: Kill all beam processes
pkill -9 beam.smp

# Option 2: Use separate DuckDB files per product
# In config/dev.exs:
config :your_app, :duckdb_path,
  "priv/duckdb/your_app_#{System.get_env("PRISMATIC_PRODUCT", "default")}.db"
```

### Issue 7: Compilation Warnings About Config

**Symptom**: Warnings about `Application.get_env/2` at compile time

**Cause**: Phoenix config evaluated at compile time, not runtime

**Solution**: Use runtime config in `config/runtime.exs`:
```elixir
# config/runtime.exs
import Config

if config_env() == :dev do
  product = System.get_env("PRISMATIC_PRODUCT")

  if product == "your_product" do
    config :your_app_web, YourAppWeb.Endpoint,
      http: [ip: {127, 0, 0, 1}, port: 4004],
      server: true
  end
end
```

---

## Examples

### Example 1: Complete AI Drift Setup

**Product**: AI Drift (HR Decision Drift Detection)
**Port**: 4002
**Apps**: `ai_drift`, `ai_drift_web`

#### File 1: `lib/mix/tasks/ai_drift.server.ex`

```elixir
defmodule Mix.Tasks.AiDrift.Server do
  @shortdoc "Starts AI Drift Web server in isolation (port 4002)"

  use Mix.Task

  @impl true
  def run(_args) do
    System.put_env("_PRODUCT_TASK_RUNNING", "true")
    Code.require_file("lib/mix/tasks/helpers/product_isolation_helper.ex")
    Mix.Tasks.Helpers.ProductIsolationHelper.setup_product_environment(:ai_drift, 4002)

    IO.puts("[info] Starting AI Drift Web on http://localhost:4002")
    Mix.Task.run("phx.server", [])
    :timer.sleep(:infinity)
  end
end
```

#### File 2: `apps/ai_drift_web/config/dev.exs`

```elixir
import Config

config :ai_drift_web, AiDriftWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "ai_drift_dev_secret_key_base",
  watchers: []
```

#### File 3: Update `lib/mix/tasks/helpers/product_isolation_helper.ex`

```elixir
# Add to port mapping
def get_port_for_product(product) do
  case product do
    :perimeter -> String.to_integer(System.get_env("PORT") || "4001")
    :ai_drift -> String.to_integer(System.get_env("PORT") || "4002")
    # ...
  end
end

# Add to endpoint list
endpoints = [
  {:sparkline, SparklineWeb.Endpoint},
  {:ai_drift_web, AiDriftWeb.Endpoint},  # ← Added
  # ...
]

# Add start rule
defp should_endpoint_start?(:ai_drift_web, :ai_drift), do: true
```

#### Usage:

```bash
# Start AI Drift server in isolation
env STANDALONE=true PRISMATIC_PRODUCT=ai_drift PRISMATIC_MCP_DISABLED=1 PORT=4002 MIX_ENV=dev mix ai_drift.server

# Or use mix task directly (with helper)
mix ai_drift.server

# Access Swagger UI
open http://localhost:4002/api/ai-drift/swagger
```

### Example 2: Safe MCP Integration in Custom Module

**Before (Unsafe)**:
```elixir
defmodule AiDrift.DecisionLogger do
  alias Prismatic.MCP.Blackboard  # ❌ UNSAFE

  def log_decision(decision_id, metadata) do
    # ❌ Will crash when MCP disabled
    Blackboard.put("decisions:log", decision_id, metadata)
  end

  def get_decision_history(decision_id) do
    # ❌ Will crash when MCP disabled
    Blackboard.get("decisions:log", decision_id)
  end
end
```

**After (Safe)**:
```elixir
defmodule AiDrift.DecisionLogger do
  require Logger
  alias PrismaticKernel.MCPSafe  # ✅ SAFE

  @frame "decisions:log"

  def log_decision(decision_id, metadata) do
    # ✅ Safe with graceful degradation
    case MCPSafe.blackboard_put(@frame, decision_id, metadata) do
      {:ok, _metadata} ->
        Logger.debug("Decision logged to MCP", decision_id: decision_id)
        {:ok, decision_id}

      {:error, :mcp_disabled} ->
        # Graceful fallback - log to standard logger instead
        Logger.info("Decision logged (MCP disabled - using Logger fallback)",
          decision_id: decision_id,
          metadata: metadata
        )
        {:ok, decision_id}

      {:error, reason} ->
        Logger.error("Failed to log decision",
          decision_id: decision_id,
          reason: inspect(reason)
        )
        {:error, reason}
    end
  end

  def get_decision_history(decision_id) do
    # ✅ Safe with graceful degradation
    case MCPSafe.blackboard_get(@frame, decision_id) do
      {:ok, %{value: metadata}} ->
        {:ok, metadata}

      {:error, :mcp_disabled} ->
        # Graceful fallback - return empty history
        Logger.debug("MCP disabled - no decision history available")
        {:ok, nil}

      {:error, :not_found} ->
        {:ok, nil}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

---

## Summary

**Critical Success Factors**:

1. ✅ **Complete Endpoint Config** - Always set full config including `:http`, `:server`, `:port`
2. ✅ **MCPSafe Wrapper** - NEVER call MCP directly, always use `PrismaticKernel.MCPSafe`
3. ✅ **Search for Aliases** - Find hidden unsafe calls via `git grep "alias.*Blackboard"`
4. ✅ **Update Helper** - Add your product to ALL 3 sections in `product_isolation_helper.ex`
5. ✅ **Verify at Each Step** - Use checklist to confirm configuration before testing
6. ✅ **Test Isolation** - Verify other apps (Sparkline, MCP, Agents) are skipped

**Time Estimate**: 2-4 hours for complete setup of new isolated product server

**Next Steps After Setup**:
1. Add comprehensive tests
2. Document API endpoints
3. Configure CI/CD for isolated builds
4. Set up monitoring and health checks
5. Create deployment documentation

---

**Version**: 1.0.0
**Authority**: Product Isolation Framework
**Based on**: Perimeter Implementation (2026-01-30)

*Built with precision. Ready for production.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
