+++
title = "Umbrella Application"
weight = 6
[extra]
description = "Elixir/OTP project structure with 90 interconnected apps under a single repository"
category = "architecture"
related_terms = ["otp", "supervision-tree", "adapter-pattern", "umbrella", "hex", "mix", "openapi-spec", "phoenix-liveview"]
+++

## Definition and Overview

An Umbrella Application is an Elixir/OTP project structure that houses multiple interconnected applications within a single repository under a shared `apps/` directory. Each child application maintains its own `mix.exs`, dependencies, supervision tree, configuration, and test suite while sharing a common build system, dependency resolution, and deployment pipeline. This structure enables modular architecture with clear compile-time boundaries between domains while avoiding the operational complexity of distributed microservices.

The umbrella pattern addresses a fundamental tension in software architecture: the need for both modularity (clear boundaries, independent development, isolated failure) and integration (shared data types, direct function calls, coordinated deployment). Microservices provide modularity but impose distributed systems complexity -- network latency, serialization overhead, service discovery, partial failure handling. Monoliths provide integration but resist modularity -- everything depends on everything, changes in one area affect others, testing requires the entire system. Umbrella applications provide a third option: monorepo modularity with monolith integration.

In an umbrella project, each child application is a first-class OTP application with its own `Application` module, supervision tree, and process hierarchy. Applications declare dependencies on each other explicitly in their `mix.exs` files, and the compiler enforces these boundaries -- an application cannot call modules from another application unless it declares the dependency. This compile-time enforcement prevents the gradual erosion of boundaries that plagues monolithic applications, where any module can call any other module.

The deployment model for umbrella applications differs from microservices. All child applications are compiled into a single OTP release and run within a single BEAM virtual machine instance. This means inter-application communication uses direct function calls (microsecond latency) rather than network requests (millisecond latency), applications share the same ETS tables and process registry, and a single deployment unit contains the entire system. The trade-off is that all applications must be deployed together, but the benefit is dramatically simpler operations.

The Prismatic Platform uses an umbrella structure containing 90 OTP applications, from foundational layers (`prismatic_storage_core`, `prismatic`) to domain-specific systems (`prismatic_perimeter`, `prismatic_agents`, `prismatic_web`) to specialized adapters (`prismatic_storage_ets`, `prismatic_storage_ecto`, `prismatic_storage_meilisearch`). This structure supports the platform's 6,652 Elixir source files, 5,532 test files, and enables teams of agents to work on isolated domains without creating conflicts across the codebase.

## Technical Deep Dive

### Umbrella Project Structure

The Prismatic Platform follows the standard Elixir umbrella layout:

```
prismatic-platform/
  mix.exs                    # Root mix.exs (umbrella config)
  mix.lock                   # Shared dependency lock file
  config/
    config.exs               # Shared configuration
    dev.exs                  # Development overrides
    test.exs                 # Test configuration
    prod.exs                 # Production configuration
    runtime.exs              # Runtime configuration
  apps/
    prismatic_storage_core/  # Foundation: traits, protocols, behaviours
      mix.exs                # Own deps: none (leaf application)
      lib/
      test/
    prismatic/               # Core: coordination, API facades
      mix.exs                # Deps: prismatic_storage_core, ...
      lib/
      test/
    prismatic_web/           # Web: Phoenix, LiveView
      mix.exs                # Deps: prismatic, phoenix, ...
      lib/
      test/
    prismatic_perimeter/     # EASM: scanning, rating, compliance
      mix.exs                # Deps: prismatic, prismatic_storage_core, ...
      lib/
      test/
    ...                      # 86 more applications
```

### Application Dependency Management

Each child application declares its dependencies explicitly:

```elixir
# apps/prismatic_perimeter/mix.exs
defmodule PrismaticPerimeter.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_perimeter,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [plt_add_apps: [:ex_unit]],
      aliases: aliases()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticPerimeter.Application, []}
    ]
  end

  defp deps do
    [
      # Umbrella dependencies (compile-time enforced)
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic, in_umbrella: true},

      # External dependencies
      {:jason, "~> 1.4"},
      {:req, "~> 0.5"},
      {:telemetry, "~> 1.2"}
    ]
  end

  defp aliases do
    [
      quality: ["compile --warnings-as-errors", "credo --strict", "dialyzer"]
    ]
  end
end
```

### Per-Application Supervision Trees

Each umbrella application defines its own supervision tree:

```elixir
defmodule PrismaticPerimeter.Application do
  @moduledoc """
  OTP Application for Prismatic Perimeter EASM.
  Defines the supervision tree for scanning, rating, and compliance.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Core data stores
      PrismaticPerimeter.AssetStore,
      PrismaticPerimeter.RatingCache,

      # Scanning subsystem
      {PrismaticPerimeter.Scanner.Supervisor, []},

      # Rating engine
      PrismaticPerimeter.Rating.Engine,

      # Compliance assessor
      PrismaticPerimeter.Compliance.Assessor,

      # Task supervisor for parallel operations
      {Task.Supervisor, name: PrismaticPerimeter.TaskSupervisor}
    ]

    opts = [strategy: :rest_for_one, name: PrismaticPerimeter.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### Compile-Time Boundary Enforcement

The compiler prevents unauthorized cross-application dependencies:

```elixir
defmodule PrismaticPerimeter.Example do
  # This works -- prismatic_storage_core is a declared dependency
  alias PrismaticStorageCore.Traits.StorageAdapter

  # This works -- prismatic is a declared dependency
  alias Prismatic.Coordinator

  # This would fail at compile time if prismatic_web is NOT
  # listed in deps -- the compiler enforces the boundary
  # alias PrismaticWeb.Router  # CompileError if not in deps
end
```

### Dependency Graph

The platform's dependency graph forms a directed acyclic graph (DAG):

```
Layer 0 (no deps):     prismatic_storage_core
                              |
Layer 1 (core deps):   prismatic_storage_ets
                       prismatic_storage_ecto
                       prismatic_storage_meilisearch
                              |
Layer 2 (platform):    prismatic
                       prismatic_agents
                       prismatic_safety
                              |
Layer 3 (domain):      prismatic_perimeter
                       prismatic_visitor_intelligence
                       prismatic_claude
                              |
Layer 4 (interface):   prismatic_web
                       prismatic_api
```

## Architecture and Implementation

### Application Categories

The 90 umbrella applications fall into distinct architectural categories:

| Category | Count | Examples | Role |
|----------|-------|---------|------|
| Foundation | 5 | `prismatic_storage_core`, `prismatic_types` | Shared traits, protocols, types |
| Storage Adapters | 6 | `prismatic_storage_ets`, `prismatic_storage_ecto` | Data persistence implementations |
| Core Platform | 8 | `prismatic`, `prismatic_agents`, `prismatic_safety` | Platform coordination and quality |
| Domain Applications | 40+ | `prismatic_perimeter`, `prismatic_claude` | Business logic domains |
| Web/API | 3 | `prismatic_web`, `prismatic_api` | User-facing interfaces |
| Testing/Tooling | 10+ | `prismatic_test_helpers`, `prismatic_benchmarks` | Development infrastructure |
| Security | 8 | `prismatic_dark_*` | Color Team implementations |

### Cross-Application Communication Patterns

| Pattern | Mechanism | Latency | Use Case |
|---------|-----------|---------|----------|
| Direct function call | `Module.function(args)` | Microseconds | Synchronous queries |
| GenServer call | `GenServer.call(name, msg)` | Microseconds | Stateful operations |
| PubSub broadcast | `Phoenix.PubSub.broadcast/3` | Microseconds | Event notification |
| Telemetry events | `:telemetry.execute/3` | Microseconds | Observability |
| Task.async | `Task.async(fn -> ... end)` | Microseconds | Parallel computation |

### Build and Test Isolation

```bash
# Compile all applications
mix compile

# Compile a single application
mix compile --app prismatic_perimeter

# Run all tests
mix test

# Run tests for a single application
mix test apps/prismatic_perimeter/test/

# Run quality checks across all applications
mix quality.gates

# Run quality checks for a single application
cd apps/prismatic_perimeter && mix quality
```

## Usage in Prismatic Platform

### Creating a New Umbrella Application

```bash
# Generate new application
cd apps
mix new prismatic_new_domain --sup

# Configure umbrella paths in mix.exs
# Add in_umbrella dependencies
# Define Application module with supervision tree
# Create CLAUDE.md documentation
```

### Inter-Application Usage

```elixir
# From prismatic_web, calling prismatic_perimeter
defmodule PrismaticWeb.PerimeterLive.Dashboard do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    # Direct function call to another umbrella app
    {:ok, rating} = PrismaticPerimeter.security_rating("example.com")

    {:ok, assign(socket, rating: rating)}
  end
end

# From prismatic_api, calling prismatic
defmodule PrismaticApi.DispatchController do
  def dispatch(conn, %{"app" => app, "action" => action} = params) do
    # Generic dispatch across umbrella apps
    result = Prismatic.dispatch(app, action, params)
    json(conn, result)
  end
end
```

### Application Registry

```elixir
# List all umbrella applications
Mix.Project.apps_paths()
# => %{prismatic: "apps/prismatic", prismatic_web: "apps/prismatic_web", ...}

# Check application dependencies
Application.spec(:prismatic_perimeter, :applications)
# => [:kernel, :stdlib, :elixir, :logger, :prismatic_storage_core, :prismatic]
```

## Best Practices

1. **Enforce strict dependency direction**. Dependencies should flow from higher layers (web, API) toward lower layers (core, storage). Never create circular dependencies between applications. Use `mix xref graph` to verify the dependency DAG.

2. **Keep foundation applications dependency-free**. Applications like `prismatic_storage_core` that define traits and protocols should have zero umbrella dependencies. This ensures they can be compiled first and used by all other applications.

3. **One supervision tree per application**. Each application should define its own `Application` module with a supervision tree. Do not rely on parent applications to supervise your processes.

4. **Test applications in isolation**. Each application's test suite should run independently. Cross-application integration tests belong in a dedicated test application or the root test suite.

5. **Document application boundaries in CLAUDE.md**. Every application should have a `CLAUDE.md` file that describes its purpose, public API, dependencies, and architectural constraints. This serves as the primary documentation for agent-driven development.

## Common Pitfalls

- **Circular dependencies between applications**: Application A depends on B and B depends on A. The compiler will reject this, but it can be subtle when the cycle involves three or more applications. Use `mix xref graph --format=cycles` to detect cycles.

- **Leaking internal modules across boundaries**: Applications that expose internal implementation details force consumers to depend on unstable interfaces. Define clear public API modules and use `@moduledoc false` for internal modules.

- **Shared configuration confusion**: Umbrella applications share `config/config.exs`, which can lead to configuration key collisions. Namespace configuration under the application name: `config :prismatic_perimeter, key: value`.

- **Testing with cross-application side effects**: Tests in one application that depend on processes or state from another application create fragile, order-dependent test suites. Mock or stub cross-application dependencies in tests.

- **Deploying individual applications independently**: While umbrella applications can be compiled independently, they are designed to be deployed together as a single OTP release. Attempting to deploy individual applications creates version skew and compatibility issues.

## Related Concepts

- [OTP](@/glossary/otp.md) -- The application framework underlying the umbrella structure
- [Supervision Tree](@/glossary/supervision-tree.md) -- Per-app process management hierarchies
- [Adapter Pattern](@/glossary/adapter-pattern.md) -- Cross-app storage abstraction layer
- [Phoenix LiveView](@/glossary/phoenix-liveview.md) -- Web framework application within the umbrella
- [Elixir](@/glossary/elixir.md) -- The language providing umbrella project tooling
- [BEAM](@/glossary/beam.md) -- Virtual machine hosting all umbrella applications
- [Sparkline](@/glossary/sparkline.md) -- Contract-locked interfaces between applications

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory with all 90 umbrella applications

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)