+++
title = "Mix"
weight = 12
[extra]
category = "infrastructure"
subcategory = "build-tools"
description = "Elixir build tool providing project creation, compilation, testing, dependency management, and custom task execution"
keywords = ["build-tool", "elixir", "compilation", "dependency-management", "task-runner", "umbrella-projects", "hex-packages"]
related_terms = ["hex", "exunit", "umbrella-application", "quality-gates", "umbrella", "elixir"]
complexity = "intermediate"
implementation_guide = "yes"
code_examples = "yes"
best_practices = "yes"
use_cases = ["project-management", "build-automation", "dependency-resolution", "task-execution", "release-building"]
prerequisites = ["elixir-basics", "command-line", "project-structure"]
learning_path = ["elixir-installation", "project-creation", "dependency-management", "custom-tasks"]
difficulty = "beginner-intermediate"
time_to_learn = "1-2 weeks"
industry_usage = "high"
pattern_type = "build-system"
architecture_layer = "tooling"
quality_gates = ["compilation-success", "dependency-resolution", "task-execution"]
testing_approach = ["unit-testing", "integration-testing", "task-testing"]
monitoring = ["build-times", "compilation-warnings", "task-performance"]
scalability = "project-wide"
core_features = ["compilation", "dependency-management", "task-system", "umbrella-projects", "releases"]
integration_points = ["hex", "elixir-compiler", "otp", "external-tools"]
task_types = ["built-in", "custom", "third-party", "domain-specific"]
project_types = ["single-app", "umbrella", "library", "web-application"]
+++

## Definition

Mix is Elixir's built-in build tool and project lifecycle manager, responsible for every aspect of an Elixir project from creation through compilation, testing, dependency management, release building, and custom task execution. Unlike ecosystems that require separate tools for building (Make/CMake), testing (pytest/JUnit), dependency management (pip/Maven), and task running (Rake/Gulp), Mix unifies all of these concerns into a single, extensible tool that ships with every Elixir installation.

Mix's power lies in its extensibility through custom tasks. Any Elixir module that follows the `Mix.Task` behaviour becomes a command-line tool invocable as `mix task_name`. This extensibility mechanism turns Mix into a platform-specific CLI framework -- projects can define arbitrarily complex tooling that integrates naturally with Elixir's compilation pipeline, dependency graph, and configuration system. The Prismatic Platform exploits this capability extensively, with over 100 custom Mix tasks powering everything from quality enforcement to autonomous evolution.

The `mix.exs` file serves as the project's central configuration point, defining the project name, version, dependencies, compilation options, test configuration, release settings, and application metadata. For umbrella projects (multi-application monorepos), Mix manages inter-application dependencies, shared configuration, and coordinated compilation across all child applications.

## Core Task System

Mix ships with a comprehensive set of built-in tasks that cover the standard development lifecycle:

### Built-in Tasks

| Task | Description | Common Flags |
|------|-------------|-------------|
| `mix new` | Create a new project or umbrella application | `--umbrella`, `--app`, `--module` |
| `mix compile` | Compile the project and its dependencies | `--warnings-as-errors`, `--force` |
| `mix test` | Run the test suite via [ExUnit](@/glossary/exunit.md) | `--cover`, `--stale`, `--trace` |
| `mix deps.get` | Fetch and install dependencies from [Hex](@/glossary/hex.md) | `--only` |
| `mix deps.compile` | Compile fetched dependencies | `--force` |
| `mix format` | Auto-format Elixir source code | `--check-formatted`, `--dry-run` |
| `mix release` | Build an OTP [release](@/glossary/release.md) for deployment | `--overwrite`, `--path` |
| `mix ecto.migrate` | Run [Ecto](@/glossary/ecto.md) database migrations | `--step`, `--to` |
| `mix ecto.rollback` | Reverse database migrations | `--step`, `--to` |
| `mix phx.server` | Start the [Phoenix](@/glossary/phoenix.md) web server | - |
| `mix phx.routes` | Display all configured routes | - |
| `mix xref` | Cross-reference analysis for dependencies | `graph`, `callers`, `unreachable` |
| `mix dialyzer` | Run [Dialyzer](@/glossary/dialyzer.md) static analysis | `--format`, `--quiet` |

### Task Execution Model

Mix tasks are Elixir modules that implement the `Mix.Task` behaviour. When invoked, Mix compiles the project (if needed), resolves the task module, calls its `run/1` function with command-line arguments, and returns the result. Tasks can depend on other tasks, and Mix ensures each dependency runs at most once per invocation:

```elixir
defmodule Mix.Tasks.Quality.Gates do
  @moduledoc "Run all quality gate checks for the Prismatic Platform."
  use Mix.Task

  @shortdoc "Run quality gates (compile, credo, dialyzer, tests)"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: [fast: :boolean, verbose: :boolean])

    checks = [
      {"Compilation", &run_compilation/1},
      {"Credo", &run_credo/1},
      {"Dialyzer", &run_dialyzer/1},
      {"Tests", &run_tests/1}
    ]

    results = Enum.map(checks, fn {name, check_fn} ->
      Mix.shell().info("Running #{name}...")
      {name, check_fn.(opts)}
    end)

    failed = Enum.filter(results, fn {_, result} -> result != :ok end)

    if Enum.empty?(failed) do
      Mix.shell().info("All quality gates passed.")
    else
      Mix.raise("Quality gates failed: #{inspect(Enum.map(failed, &elem(&1, 0)))}")
    end
  end
end
```

## Umbrella Project Support

Mix's umbrella project support is fundamental to the Prismatic Platform's architecture. An umbrella project is a monorepo containing multiple Elixir applications, each with its own `mix.exs`, source code, tests, and configuration, managed under a single top-level `mix.exs`:

```
prismatic-platform/          # Umbrella root
  mix.exs                    # Root mix.exs (umbrella config)
  config/                    # Shared configuration
    config.exs
    dev.exs
    test.exs
    prod.exs
  apps/                      # Child applications
    prismatic/               # Core application
      mix.exs
      lib/
      test/
    prismatic_web/           # Phoenix web UI (port 4000)
      mix.exs
      lib/
      test/
    prismatic_api/           # REST API (port 4004)
      mix.exs
      lib/
      test/
    prismatic_perimeter/     # EASM module
      mix.exs
      lib/
      test/
    ...                      # 86 more applications
```

### Umbrella Dependency Management

Within an umbrella, applications can depend on each other using the `in_umbrella: true` option:

```elixir
# apps/prismatic_web/mix.exs
defp deps do
  [
    {:prismatic, in_umbrella: true},
    {:prismatic_perimeter, in_umbrella: true},
    {:prismatic_storage_ecto, in_umbrella: true},
    {:phoenix, "~> 1.7"},
    {:phoenix_live_view, "~> 1.0"}
  ]
end
```

Mix resolves these inter-application dependencies at compile time, ensuring correct compilation order and detecting circular dependencies. The `mix compile` command at the umbrella root compiles all applications in dependency order, while `mix test` runs all test suites across all applications.

## Compilation Pipeline

Mix's compilation pipeline provides several features critical for large codebases:

| Feature | Description |
|---------|-------------|
| **Incremental compilation** | Only recompiles files whose dependencies have changed |
| **Dependency tracking** | Tracks cross-module dependencies for precise recompilation |
| **Warnings as errors** | `--warnings-as-errors` flag fails compilation on any warning |
| **Protocol consolidation** | Optimizes protocol dispatch at compile time |
| **Code paths** | Manages BEAM code paths for all applications and dependencies |

```elixir
# Prismatic enforces zero-warning compilation
# mix.exs configuration
def project do
  [
    elixirc_options: [warnings_as_errors: true],
    # ... other config
  ]
end
```

The Prismatic Platform mandates `warnings_as_errors: true` across all 90 umbrella applications, ensuring that no warning -- unused variables, deprecated function calls, unreachable code -- can enter the codebase. This is enforced by both the compilation configuration and the pre-commit quality gates.

## Dependency Management with Hex

Mix integrates with [Hex](@/glossary/hex.md), the package manager for the Erlang ecosystem, for external dependency management. Dependencies are declared in `mix.exs` and resolved by Mix's dependency resolver:

```elixir
defp deps do
  [
    # Hex packages with version constraints
    {:phoenix, "~> 1.7.18"},
    {:ecto_sql, "~> 3.12"},
    {:postgrex, "~> 0.19"},

    # Git dependencies
    {:custom_lib, git: "https://github.com/org/custom_lib.git", branch: "main"},

    # Path dependencies (umbrella siblings)
    {:prismatic, in_umbrella: true},

    # Development/test only dependencies
    {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
    {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
    {:excoveralls, "~> 0.18", only: :test}
  ]
end
```

Mix generates a `mix.lock` file that pins exact versions for reproducible builds. The lock file is committed to version control, ensuring all developers and CI environments use identical dependency versions.

## Configuration Management

Mix provides a multi-layer configuration system that supports environment-specific overrides:

```elixir
# config/config.exs -- shared configuration
import Config

config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: "localhost"],
  render_errors: [formats: [html: PrismaticWeb.ErrorHTML]]

config :prismatic_storage_ecto, PrismaticStorage.Repo,
  pool_size: 10

# Import environment-specific config
import_config "#{config_env()}.exs"

# config/dev.exs -- development overrides
import Config

config :prismatic_web, PrismaticWeb.Endpoint,
  http: [port: 4000],
  debug_errors: true,
  code_reloader: true

# config/runtime.exs -- runtime configuration (from environment variables)
import Config

if config_env() == :prod do
  config :prismatic_storage_ecto, PrismaticStorage.Repo,
    url: System.fetch_env!("DATABASE_URL"),
    pool_size: String.to_integer(System.get_env("POOL_SIZE", "20"))
end
```

The configuration cascade flows: `config.exs` -> `{env}.exs` -> `runtime.exs`, with later files overriding earlier ones. Runtime configuration (`runtime.exs`) is evaluated at application startup rather than compile time, enabling configuration from environment variables in production deployments.

## Custom Mix Tasks in Prismatic

The Prismatic Platform defines over 100 custom Mix tasks organized by domain:

| Domain | Tasks | Examples |
|--------|-------|---------|
| **Quality** | 15+ | `mix quality.gates`, `mix quality.enforce_standard`, `mix quality.standardize_mix` |
| **Evolution** | 8+ | `mix autoheal.baseline`, `mix autoheal.cycle`, `mix autoevolve.mega`, `mix autoevolve.status` |
| **Git Trees** | 10+ | `mix git_trees`, `mix git_trees list`, `mix git_trees find`, `mix git_trees apps` |
| **SEADF** | 5+ | `mix seadf status`, `mix seadf evolve`, `mix seadf heal` |
| **Promo** | 3+ | `mix promo.enhance`, `mix promo.enhance --section agents` |
| **Supervisor** | 3+ | `mix supervisor`, `mix supervisor.discover`, `mix supervisor deps` |
| **Database** | 5+ | `mix ecto.migrate`, `mix ecto.rollback`, `mix ecto.setup` |

These tasks form the operational backbone of the platform, invoked manually during development, automatically by the CI/CD pipeline, and programmatically by the session lifecycle hooks during Claude sessions.

## Release Building

Mix builds OTP [releases](@/glossary/release.md) -- self-contained deployment packages that include the Erlang runtime, all compiled BEAM bytecode, and application configuration:

```elixir
# Release configuration in mix.exs
def project do
  [
    releases: [
      prismatic: [
        include_executables_for: [:unix],
        applications: [
          prismatic_web: :permanent,
          prismatic_api: :permanent,
          prismatic_agents: :permanent,
          runtime_tools: :permanent
        ],
        steps: [:assemble, :tar]
      ]
    ]
  ]
end
```

The `mix release` command produces a tarball that can be deployed to any compatible Linux system without installing Erlang or Elixir. The Prismatic Platform builds releases inside [Docker](@/glossary/docker.md) multi-stage builds for deployment to [Fly.io](@/glossary/fly-io.md).

## Related Terms

- [Hex](@/glossary/hex.md) - Package manager integrated with Mix for dependency management
- [ExUnit](@/glossary/exunit.md) - Test framework executed via `mix test`
- [Ecto](@/glossary/ecto.md) - Database toolkit with Mix tasks for migrations
- [Phoenix](@/glossary/phoenix.md) - Web framework with Mix tasks for server management
- [Dialyzer](@/glossary/dialyzer.md) - Static analysis tool invoked via `mix dialyzer`
- [Release](@/glossary/release.md) - OTP release built with `mix release`
- [Docker](@/glossary/docker.md) - Container builds using Mix releases
- [BEAM](@/glossary/beam.md) - Virtual machine executing compiled Mix output
- [Typespec](@/glossary/typespec.md) - Type specifications checked during compilation
- [Code Coverage](@/glossary/code-coverage.md) - Test coverage measured via `mix test --cover`

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
- [Quality Gates](@/glossary/quality-gates.md) - Quality enforcement via custom Mix tasks
- [Observability](@/glossary/observability.md) - Monitoring infrastructure triggered by Mix tasks

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)