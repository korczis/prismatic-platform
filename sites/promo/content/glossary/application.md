+++
title = "Application"
weight = 14
[extra]
category = "technology"
description = "OTP packaging unit with supervised process trees and lifecycle management"
related_terms = ["otp", "supervision-tree", "umbrella-application", "mix", "supervisor", "beam"]
+++

## Definition and Overview

An OTP Application is the fundamental packaging and lifecycle unit in the Erlang/OTP ecosystem. Each application defines a supervision tree of processes, configuration, and dependencies that start and stop as a unit. Applications declare their dependencies explicitly, ensuring correct boot order across a system. The Application behaviour's `start/2` callback initializes the top-level supervisor, while `stop/1` handles graceful shutdown. In Elixir, applications are defined in `mix.exs` and managed by the Mix build tool.

The concept of an OTP Application is more than a library or package -- it represents a running component of a system with its own lifecycle, state, and process hierarchy. When an application starts, it launches a supervision tree that manages all of its worker processes. When it stops, it gracefully shuts down that entire tree. This lifecycle management is what distinguishes OTP Applications from simple code libraries: they are living, running subsystems.

OTP Applications form the building blocks of Erlang/Elixir systems. A production release is composed of multiple applications, each responsible for a specific domain or capability. The BEAM virtual machine starts applications in dependency order, ensuring that foundational services (logging, database connections, configuration) are available before application-level code attempts to use them.

## Technical Deep Dive

### Application Behaviour

The Application behaviour defines two callbacks that control the application lifecycle:

```elixir
defmodule MyApp.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      MyApp.Repo,
      {Phoenix.PubSub, name: MyApp.PubSub},
      MyApp.Endpoint
    ]

    opts = [strategy: :one_for_one, name: MyApp.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def stop(_state) do
    :ok
  end
end
```

The `start/2` callback receives a start type (`:normal`, `:takeover`, or `:failover` for distributed applications) and application arguments. It must return `{:ok, pid}` where `pid` is the top-level supervisor.

### Start Types

| Type | Description | Use Case |
|------|-------------|----------|
| `:normal` | Standard startup | Default for all local applications |
| `:takeover` | Distributed takeover from another node | Multi-node failover scenarios |
| `:failover` | Failover from a crashed node | High-availability distributed systems |

### Application Specification

Every application is defined by a specification in `mix.exs`:

```elixir
defmodule MyApp.MixProject do
  use Mix.Project

  def project do
    [
      app: :my_app,
      version: "1.0.0",
      elixir: "~> 1.19",
      deps: deps()
    ]
  end

  def application do
    [
      mod: {MyApp.Application, []},
      extra_applications: [:logger, :runtime_tools],
      registered: [MyApp.Supervisor, MyApp.Registry]
    ]
  end
end
```

Key fields in the application specification:

| Field | Purpose |
|-------|---------|
| `mod` | Module implementing the Application behaviour |
| `extra_applications` | OTP applications to start before this one |
| `registered` | Named processes this application registers (for conflict detection) |
| `env` | Default configuration values |
| `applications` | Runtime dependencies (auto-detected from `deps`) |

### Dependency Management

OTP applications declare their dependencies explicitly, and the BEAM runtime starts them in topological order. Mix automatically infers runtime dependencies from the `deps` function, but developers can add additional OTP applications through `extra_applications`:

```
startup order: kernel -> stdlib -> elixir -> logger -> ecto -> phoenix -> my_app
```

If application A depends on application B, B is guaranteed to be fully started (supervision tree initialized, all processes running) before A's `start/2` callback executes.

### Configuration

Each application has its own configuration namespace, accessed via `Application.get_env/3`:

```elixir
# config/config.exs
config :my_app,
  database_url: "postgres://localhost/my_app",
  pool_size: 10

# Runtime access
Application.get_env(:my_app, :database_url)
# => "postgres://localhost/my_app"
```

Configuration is loaded at compile time from `config/config.exs` and at runtime from `config/runtime.exs`, providing both build-time defaults and environment-specific overrides.

## Architecture and Implementation

### Application Controller

The BEAM's application controller is a system process that manages the lifecycle of all applications. It maintains a state machine for each application:

```
:loaded -> :starting -> :started -> :stopping -> :stopped
```

The controller ensures that:
1. Dependencies are started before dependents
2. Only one instance of each application runs per node
3. Application crashes are reported and handled according to the start type
4. Shutdown proceeds in reverse dependency order

### Process Hierarchy

Each application owns a supervision tree rooted at its top-level supervisor:

```
Application Controller
  |
  +-- MyApp.Supervisor (top-level)
       |
       +-- MyApp.Repo (Ecto database pool)
       |
       +-- MyApp.PubSub (Phoenix PubSub)
       |
       +-- MyApp.Endpoint (Phoenix HTTP server)
       |    |
       |    +-- Cowboy listener processes
       |    +-- WebSocket handler processes
       |
       +-- MyApp.Workers.Supervisor
            |
            +-- Worker 1
            +-- Worker 2
            +-- ...
```

### Application Types

Elixir/OTP distinguishes between two application types:

| Type | Has Supervision Tree | Examples |
|------|---------------------|----------|
| Regular | Yes (`mod` specified) | Phoenix apps, GenServer-based services |
| Library | No (code only) | Utility libraries, protocol definitions |

Library applications provide modules and functions but do not start any processes. They are loaded into the VM but have no runtime lifecycle.

## Usage in Prismatic Platform

The Prismatic Platform is structured as an umbrella containing 89 OTP applications under the `apps/` directory. This architecture provides domain isolation, independent compilation, and granular dependency management.

### Application Categories

| Category | Count | Examples |
|----------|-------|---------|
| Core | 5 | `prismatic`, `prismatic_web`, `prismatic_api` |
| Storage | 8 | `prismatic_storage_core`, `prismatic_storage_ets`, `prismatic_storage_ecto` |
| Intelligence | 12 | `prismatic_agents`, `prismatic_osint`, `prismatic_visitor_intelligence` |
| Security | 8 | `prismatic_perimeter`, `prismatic_dark`, `prismatic_safety` |
| Infrastructure | 15 | `prismatic_supervisor`, `prismatic_claude`, `prismatic_telemetry` |
| Domain | 41 | Feature-specific applications |

### PrismaticSupervisor Orchestration

The `PrismaticSupervisor` application orchestrates dependency-aware startup across all 89 apps:

```elixir
defmodule PrismaticSupervisor.Application do
  use Application

  @impl true
  def start(_type, _args) do
    # Auto-discover all umbrella applications
    {:ok, apps} = PrismaticSupervisor.AutoDiscovery.scan()

    # Build dependency graph
    {:ok, graph} = PrismaticSupervisor.DependencyResolver.resolve(apps)

    # Start in topological order with domain grouping
    children = PrismaticSupervisor.DomainSupervisor.build_children(graph)

    opts = [strategy: :one_for_one, name: PrismaticSupervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### Dependency Graph

The platform's application dependency graph forms a DAG (Directed Acyclic Graph):

```
prismatic_storage_core (foundation - no deps)
  |
  +-- prismatic_storage_ets
  +-- prismatic_storage_ecto
  +-- prismatic_storage_meilisearch
  +-- prismatic_storage_kuzu
  |
  +-- prismatic (core API)
       |
       +-- prismatic_agents (agent runtime)
       +-- prismatic_perimeter (EASM)
       +-- prismatic_web (LiveView UI)
       +-- prismatic_api (REST gateway)
```

### Quality Standardization

All 89 applications follow the universal quality standard enforced by `mix quality.enforce_standard`:

```elixir
# Every application's mix.exs includes:
def project do
  [
    app: :prismatic_example,
    version: "0.1.0",
    build_path: "../../_build",
    deps_path: "../../deps",
    elixirc_options: [warnings_as_errors: true],
    dialyzer: [plt_add_apps: [:mix]],
    test_coverage: [tool: ExCoveralls]
  ]
end
```

## Code Examples

### Creating a New Umbrella Application

```bash
# Generate a new application in the umbrella
cd apps/
mix new prismatic_example --sup

# The --sup flag generates the Application module with a supervisor
```

### Application Environment Configuration

```elixir
defmodule PrismaticPerimeter.Application do
  use Application

  @impl true
  def start(_type, _args) do
    # Read application-specific config
    scan_config = Application.get_env(:prismatic_perimeter, :scanning, [])
    rating_config = Application.get_env(:prismatic_perimeter, :rating, [])

    children = [
      {PrismaticPerimeter.Scanner, scan_config},
      {PrismaticPerimeter.RatingEngine, rating_config},
      {PrismaticPerimeter.ComplianceAssessor, []},
      PrismaticPerimeterWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: PrismaticPerimeter.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### Health Checking Applications

```elixir
defmodule PrismaticSupervisor.HealthMonitor do
  @moduledoc """
  Monitors the health of all running OTP applications.
  """

  @spec check_all() :: [{atom(), :running | :stopped | :starting}]
  def check_all do
    for {app, _desc, _vsn} <- Application.started_applications() do
      case Application.get_env(app, :health_check_module) do
        nil -> {app, :running}
        module -> {app, module.check()}
      end
    end
  end

  @spec ensure_started(atom()) :: :ok | {:error, term()}
  def ensure_started(app) do
    case Application.ensure_all_started(app) do
      {:ok, _started} -> :ok
      {:error, {app, reason}} -> {:error, {app, reason}}
    end
  end
end
```

## Best Practices

1. **One supervision tree per application** -- Each application should own exactly one supervision tree. Do not start processes outside the tree.

2. **Explicit dependency declaration** -- Never rely on implicit startup order. Always declare dependencies in `mix.exs` so the runtime guarantees correct boot sequence.

3. **Graceful shutdown** -- Implement `stop/1` for cleanup tasks (closing connections, flushing buffers). Supervision tree shutdown handles most cases automatically.

4. **Configuration over hardcoding** -- Use `Application.get_env/3` with sensible defaults rather than hardcoding values. This enables per-environment tuning.

5. **Library applications for shared code** -- Pure utility modules should be library applications (no `mod` in the app spec) to avoid unnecessary process overhead.

6. **Keep applications focused** -- Each application should own a single domain. If an application grows to cover multiple concerns, split it.

## Common Pitfalls

- **Circular dependencies**: Application A depends on B, and B depends on A. The BEAM will refuse to start. Restructure shared code into a third library application.

- **Missing `extra_applications`**: Forgetting to list `:logger` or `:runtime_tools` in `extra_applications`. Mix warns but the application may crash at runtime.

- **Heavy `start/2` callbacks**: Performing slow initialization (database migrations, file parsing) in `start/2` delays the entire boot sequence. Defer heavy work to supervised processes.

- **Hardcoded environment assumptions**: Using `Mix.env()` at runtime instead of application configuration. `Mix.env()` is a compile-time construct not available in releases.

- **Shared mutable state across applications**: Using global ETS tables or the process dictionary to share state between applications breaks isolation. Use explicit message passing or shared storage backends.

## Related Concepts

- [OTP](@/glossary/otp.md) -- Framework defining the Application behaviour and lifecycle
- [Supervision Tree](@/glossary/supervision-tree.md) -- Process hierarchy rooted in each application
- [Umbrella Application](@/glossary/umbrella-application.md) -- Multi-app project structure hosting 89 applications
- [Mix](@/glossary/mix.md) -- Build tool managing application compilation and dependencies
- [Supervisor](@/glossary/supervisor.md) -- Top-level process tree root within each application
- [BEAM](@/glossary/beam.md) -- Virtual machine providing the application runtime
- [Elixir](@/glossary/elixir.md) -- Language providing Application behaviour integration

## Further Reading

- [Elixir Application Documentation](https://hexdocs.pm/elixir/Application.html) -- Official API reference
- [OTP Design Principles](https://www.erlang.org/doc/design_principles/applications.html) -- Erlang application design guide
- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Apps](@/apps/_index.md) -- Full catalog of Prismatic umbrella applications
- [Technologies](@/technologies/_index.md) -- Technology stack details

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)