+++
title = "Mix"
weight = 63
[extra]
category = "testing"
description = "Build tool for compiling, testing, managing dependencies, and running custom tasks in Elixir projects"
url = "https://hexdocs.pm/mix/"
version = "Built-in"
icon = "mix"
color = "purple"
+++

## Overview

Mix is [Elixir](@/glossary/elixir.md)'s built-in build tool and the command-line interface through which all Prismatic Platform development operations are executed. It handles project compilation, dependency management, test execution, [release](@/glossary/release.md) building, and custom task execution -- serving as the unified entry point for the platform's entire development workflow.

The Prismatic Platform extends Mix with dozens of custom tasks that power its quality enforcement, evolution, and operational systems: `mix quality.gates`, `mix autoheal.cycle`, `mix autoevolve.mega`, `mix git_trees`, and many more. These custom tasks integrate deeply with the platform's [NO MERCY](@/capabilities/no-mercy.md) quality doctrine, blocking operations that would degrade code quality.

Mix's umbrella project support is essential for the platform's 90-application architecture, managing inter-application dependencies, coordinated compilation, and unified test execution across the entire umbrella.

## Key Features

- **Dependency Management**: [Hex](@/glossary/hex.md) package resolution with lock file
- **Compilation**: Incremental compilation with dependency tracking
- **Testing**: Parallel test execution with coverage reporting
- **Release Building**: Production release assembly with runtime configuration
- **Custom Tasks**: Extensible task system for project-specific workflows
- **Umbrella Projects**: Multi-application project management

## Platform Integration

Mix custom tasks power the platform's quality and evolution systems.

```elixir
defmodule Mix.Tasks.Quality.Gates do
  use Mix.Task

  @shortdoc "Run all quality gates"
  def run(_args) do
    gates = [
      {"Compilation", "mix compile --warnings-as-errors --force"},
      {"Formatting", "mix format --check-formatted"},
      {"Credo", "mix credo --strict"},
      {"Dialyzer", "mix dialyzer"},
      {"Tests", "mix test --cover"}
    ]

    results = Enum.map(gates, fn {name, cmd} ->
      Mix.shell().info("Running #{name}...")
      {_output, exit_code} = System.cmd("mix", String.split(cmd) |> tl(), [])
      {name, exit_code == 0}
    end)

    failed = Enum.reject(results, fn {_, passed} -> passed end)

    if failed != [] do
      Mix.raise("Quality gates failed: #{inspect(Enum.map(failed, &elem(&1, 0)))}")
    end
  end
end
```

## Configuration

```elixir
# mix.exs - Umbrella root
def project do
  [
    apps_path: "apps",
    version: "7.5.0",
    start_permanent: Mix.env() == :prod,
    deps: deps(),
    aliases: aliases(),
    preferred_cli_env: ["quality.gates": :test]
  ]
end

defp aliases do
  [
    setup: ["deps.get", "ecto.setup"],
    "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
    test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
  ]
end
```

## Related Technologies

- [Elixir](@/technologies/elixir.md) - The language Mix builds
- [ExUnit](@/technologies/exunit.md) - Testing framework run by Mix
- [Dialyzer](@/technologies/dialyzer.md) - Static analysis run through Mix
- [Credo](@/technologies/credo.md) - Code quality run through Mix

## Related Apps

- All 90 Prismatic Platform applications are built and tested with Mix
