+++
title = "Umbrella Application"
weight = 85
[extra]
description = "Elixir project structure that contains multiple OTP applications under a single repository with shared configuration"
category = "architecture"
abbreviation = "Umbrella"
related_terms = ["otp", "beam", "supervisor", "mix", "umbrella-application", "elixir"]
+++

## Definition and Overview

An umbrella application is an Elixir project structure that hosts multiple independent OTP applications within a single repository under a shared `apps/` directory. Each child application maintains its own `mix.exs`, dependencies, configuration, and test suite while sharing a common build environment and dependency resolution. The umbrella enforces compile-time dependency boundaries -- an application can only call modules from applications it explicitly declares as dependencies, preventing the accidental coupling that degrades monolithic codebases over time.

The umbrella pattern represents Elixir's answer to a decades-old architectural question: how do you structure a large application to maintain modularity without introducing the operational burden of distributed systems? The answer draws from OTP's application concept -- in Erlang/OTP, an "application" is not just a program but a self-contained unit of functionality with its own supervision tree, configuration, and lifecycle. The umbrella project takes this concept and provides build tooling that manages multiple such applications within a single repository.

The critical distinction between an umbrella application and a simple monolith is compile-time boundary enforcement. In a monolith, any module can call any other module -- there are no enforced boundaries, and over time, cross-cutting dependencies accumulate until the codebase becomes an entangled web of interdependencies. In an umbrella, each application declares its dependencies explicitly, and the Elixir compiler rejects calls to modules from undeclared dependencies. This enforcement is automatic, requires no discipline from developers, and cannot be accidentally bypassed.

The Prismatic Platform is structured as an umbrella application containing 90 OTP applications, organized across architectural layers from foundational storage traits to domain-specific systems to user-facing web interfaces. This structure provides microservice-like modularity -- independent compilation, isolated testing, explicit dependency declarations -- without the operational overhead of distributed microservices. All applications share a single BEAM node, communicating through direct function calls and message passing with microsecond latency rather than the millisecond latency of network-based inter-service communication.

The monorepo-with-boundaries approach has proven particularly effective for the Prismatic Platform's development model, where 434 runtime agents operate across the codebase. Each application provides a clear scope for agent operations: an agent working on `prismatic_perimeter` cannot accidentally modify `prismatic_web` internals because the compile-time boundaries prevent it. This architectural isolation supports both human and agent-driven development with equal effectiveness.

## Technical Deep Dive

### Mix Project Configuration

The root `mix.exs` configures the umbrella:

```elixir
# mix.exs (root)
defmodule PrismaticPlatform.MixProject do
  use Mix.Project

  def project do
    [
      apps_path: "apps",
      version: "0.1.0",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      releases: releases(),
      aliases: aliases(),
      dialyzer: [
        plt_add_apps: [:ex_unit],
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"}
      ]
    ]
  end

  defp deps do
    [
      # Shared development dependencies
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp releases do
    [
      prismatic: [
        applications: [
          prismatic: :permanent,
          prismatic_web: :permanent,
          prismatic_api: :permanent,
          prismatic_perimeter: :permanent,
          prismatic_agents: :permanent
        ]
      ]
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      quality: ["compile --warnings-as-errors", "credo --strict", "dialyzer"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
    ]
  end
end
```

### Dependency Declaration and Enforcement

Child applications declare in-umbrella dependencies:

```elixir
# apps/prismatic_perimeter/mix.exs
defp deps do
  [
    # In-umbrella dependencies -- compiler enforces boundaries
    {:prismatic_storage_core, in_umbrella: true},
    {:prismatic, in_umbrella: true},

    # External hex dependencies
    {:jason, "~> 1.4"},
    {:req, "~> 0.5"}
  ]
end
```

The compiler enforces these boundaries at compile time:

```elixir
defmodule PrismaticPerimeter.Scanner do
  # OK: prismatic_storage_core is a declared dependency
  @behaviour PrismaticStorageCore.Traits.StorageAdapter

  # OK: prismatic is a declared dependency
  alias Prismatic.Coordinator

  # COMPILE ERROR: prismatic_web is NOT a dependency
  # alias PrismaticWeb.Router.Helpers
  # => (CompileError) module PrismaticWeb.Router.Helpers is not available
end
```

### OTP Release Configuration

All umbrella applications are bundled into a single OTP release:

```elixir
defmodule PrismaticPlatform.Release do
  @moduledoc """
  Release utilities for the Prismatic Platform umbrella.
  All 90 applications deploy as a single BEAM node.
  """

  @app :prismatic

  @spec migrate() :: :ok
  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end

    :ok
  end

  @spec rollback(module(), non_neg_integer()) :: :ok
  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
    :ok
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    Application.load(@app)
  end
end
```

### Cross-Application Communication

Within the same BEAM node, applications communicate with zero serialization overhead:

```elixir
defmodule PrismaticWeb.PerimeterLive.Rating do
  @moduledoc """
  LiveView component calling across umbrella boundaries.
  Direct function calls with microsecond latency.
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(%{"domain" => domain}, _session, socket) do
    # Direct call to prismatic_perimeter (microseconds)
    {:ok, rating} = PrismaticPerimeter.security_rating(domain)

    # Direct call to prismatic_agents (microseconds)
    {:ok, agent_status} = PrismaticAgents.status(:perimeter_scanner)

    # PubSub for real-time updates (microseconds)
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "ratings:#{domain}")
    end

    {:ok, assign(socket, rating: rating, agent_status: agent_status, domain: domain)}
  end

  @impl true
  def handle_info({:rating_updated, new_rating}, socket) do
    {:noreply, assign(socket, rating: new_rating)}
  end
end
```

## Architecture and Implementation

### Architectural Layers

```
Layer 4: Interface
    prismatic_web (LiveView, port 4000)
    prismatic_api (REST/OpenAPI, port 4004)

Layer 3: Domain
    prismatic_perimeter (EASM)
    prismatic_visitor_intelligence (HAWKEYE)
    prismatic_claude (AI integration)
    prismatic_dark_* (Color Teams)

Layer 2: Platform
    prismatic (core coordination)
    prismatic_agents (agent runtime)
    prismatic_safety (quality systems)
    prismatic_supervisor (compositional supervision)

Layer 1: Storage
    prismatic_storage_ets
    prismatic_storage_ecto
    prismatic_storage_meilisearch
    prismatic_storage_kuzu

Layer 0: Foundation
    prismatic_storage_core (traits, protocols)
    prismatic_types (shared type definitions)
```

### Umbrella vs Microservices Comparison

| Aspect | Umbrella Application | Microservices |
|--------|---------------------|---------------|
| Inter-service latency | Microseconds (function call) | Milliseconds (network) |
| Deployment | Single release | Independent services |
| Data sharing | Direct ETS/process access | API calls, message queues |
| Type safety | Compile-time verification | Runtime contract testing |
| Failure isolation | OTP supervision trees | Service-level isolation |
| Scaling | Vertical (BEAM schedulers) | Horizontal (service instances) |
| Operational complexity | Single deployment target | Service discovery, load balancing |
| Development overhead | Single repo, shared deps | Per-service repos, dep management |

### Application Startup Order

The DependencyResolver ensures applications start in correct order:

```elixir
defmodule PrismaticSupervisor.DependencyResolver do
  @moduledoc """
  Resolves application startup order based on dependency graph.
  Ensures foundational applications start before dependents.
  """

  @spec resolve() :: [atom()]
  def resolve do
    apps = Mix.Project.apps_paths() |> Map.keys()

    graph = build_dependency_graph(apps)
    topological_sort(graph)
  end

  defp build_dependency_graph(apps) do
    Enum.reduce(apps, %{}, fn app, graph ->
      deps =
        Application.spec(app, :applications)
        |> Enum.filter(&(&1 in apps))

      Map.put(graph, app, deps)
    end)
  end

  defp topological_sort(graph) do
    # Kahn's algorithm for topological ordering
    do_topological_sort(graph, find_roots(graph), [])
  end
end
```

## Usage in Prismatic Platform

### Development Workflow

```bash
# Start all applications in development
iex -S mix phx.server

# Work on a single application
cd apps/prismatic_perimeter
mix test
mix compile --warnings-as-errors
mix credo --strict

# Cross-reference analysis
mix xref graph --format=dot
mix xref graph --sink prismatic_storage_core

# Find unused dependencies
mix xref graph --format=stats
```

### Adding a New Application

```bash
# Generate new supervised application
cd apps && mix new prismatic_new_domain --sup

# Required setup:
# 1. Configure mix.exs with umbrella paths
# 2. Add in_umbrella dependencies
# 3. Define Application module with supervision tree
# 4. Create CLAUDE.md documentation
# 5. Add to release configuration
# 6. Initialize Quality DNA
```

### Introspecting the Umbrella

```elixir
# List all applications
Mix.Project.apps_paths()

# Check specific app dependencies
Application.spec(:prismatic_perimeter, :applications)

# Count applications
Mix.Project.apps_paths() |> map_size()
# => 90

# Verify no circular dependencies
mix xref graph --format=cycles
```

## Best Practices

1. **Maintain unidirectional dependency flow**. Dependencies should flow from interface layers (web, API) toward foundation layers (storage, types). Circular dependencies between layers indicate architectural problems.

2. **Use `in_umbrella: true` for all inter-app dependencies**. This ensures the compiler can enforce boundaries and the build system manages compilation order correctly.

3. **Keep the dependency graph shallow**. Deep dependency chains increase compile times and make the system harder to reason about. Prefer direct dependencies over transitive chains.

4. **Define public API surfaces explicitly**. Each application should have a clear top-level module that serves as its public API. Internal modules should use `@moduledoc false` to indicate they are not part of the public interface.

5. **Run quality gates at both application and umbrella levels**. Individual application quality checks catch local issues; umbrella-wide checks catch cross-application problems like dependency cycles and inconsistent configurations.

## Common Pitfalls

- **Treating the umbrella as a monolith**: The umbrella structure provides boundaries for a reason. If every application depends on every other application, the boundaries provide no value and the project is effectively a monolith with extra build complexity.

- **Shared state through global processes**: Applications that communicate through shared ETS tables or globally registered processes bypass the dependency system. Prefer explicit function call APIs between applications.

- **Configuration key collisions**: All applications share `config/config.exs`. Without namespacing (`config :my_app, key: value`), configuration keys from different applications can collide silently.

- **Inconsistent Elixir/OTP versions across apps**: All applications in an umbrella must use the same Elixir and OTP versions. Inconsistencies cause subtle compilation and runtime issues.

- **Over-splitting into too many applications**: Each application adds compilation overhead and structural complexity. Group related functionality into single applications rather than creating one application per module.

## Related Concepts

- [OTP](@/glossary/otp.md) -- The framework providing application structure and supervision
- [BEAM](@/glossary/beam.md) -- The virtual machine hosting all umbrella applications
- [Elixir](@/glossary/elixir.md) -- The language providing umbrella project tooling via Mix
- [Supervision Tree](@/glossary/supervision-tree.md) -- Per-app process supervision hierarchies
- [Sparkline](@/glossary/sparkline.md) -- Contract-locked interfaces between applications
- [Adapter Pattern](@/glossary/adapter-pattern.md) -- Storage abstraction across applications

## See Also

- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Apps](@/apps/_index.md) -- Complete directory of all 90 umbrella applications

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)