+++
title = "Mix"
weight = 12
[extra]
category = "infrastructure"
description = "Elixir build tool providing project creation, compilation, testing, dependency management, and custom task execution."
related_terms = ["hex", "exunit", "umbrella-application", "quality-gates", "umbrella", "elixir"]
+++

## Definition

Mix is Elixir's built-in build tool that manages the entire project lifecycle: project scaffolding (`mix new`), compilation (`mix compile`), testing (`mix test`), dependency management (`mix deps.get`), and custom task execution. Mix tasks are extensible -- projects can define custom tasks for project-specific workflows. The `mix.exs` file defines project configuration, dependencies, and application metadata.

Mix integrates with Hex for package management and supports umbrella projects for multi-app codebases.

## Context in Prismatic

Mix is the primary interface for all development operations in the Prismatic Platform. Custom Mix tasks power the platform's infrastructure: `mix quality.gates` (quality enforcement), `mix git_trees` (codebase exploration), `mix autoheal.cycle` (self-healing), `mix autoevolve.mega` (evolution), and `mix seadf status` (framework monitoring). The platform defines 210+ AIAD commands, many of which map to custom Mix tasks.

## Key Characteristics

- **Custom Tasks**: Extensible task system for project-specific operations
- **Umbrella Support**: Manages multi-app projects with shared dependencies
- **Environment-Aware**: Separate configurations for dev, test, and prod environments
- **Compilation Pipeline**: Incremental compilation with dependency tracking

## Related Terms

- [Hex](@/glossary/hex.md) - Package manager integrated with Mix
- [ExUnit](@/glossary/exunit.md) - Test framework run via `mix test`
- [Umbrella Application](@/glossary/umbrella-application.md) - Multi-app structure managed by Mix
- [Quality Gates](@/glossary/quality-gates.md) - Quality system run via `mix quality.gates`

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
