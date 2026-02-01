+++
title = "Credo"
weight = 61
[extra]
category = "testing"
description = "Static code analysis tool for enforcing consistent code quality and style in Elixir projects"
url = "https://hexdocs.pm/credo/"
version = "1.7+"
icon = "credo"
color = "green"
+++

## Overview

Credo is the code quality analysis tool that enforces consistent style, design, and readability standards across the Prismatic Platform's 13,000+ Elixir files. It performs static analysis to identify code smells, complexity issues, naming violations, and consistency problems -- ensuring that the platform's codebase maintains professional quality standards.

The Prismatic Platform runs Credo in strict mode as a mandatory quality gate. Zero Credo warnings are tolerated -- every issue must be resolved before code can be merged. This enforcement has created a uniformly clean, readable codebase that any developer can navigate and understand immediately.

Credo's checks cover design principles (function length, cyclomatic complexity), consistency (naming conventions, alias ordering), readability (pipe chain formatting, string interpolation), and refactoring opportunities (duplicated code, unused variables).

## Key Features

- **Strict Mode**: Maximum enforcement of all quality checks
- **Design Checks**: Function complexity, nesting depth, arity limits
- **Consistency Checks**: Naming, alias ordering, module attribute placement
- **Readability Checks**: Pipe chains, string formatting, operator spacing
- **Refactoring Suggestions**: Unused variables, duplicated code patterns
- **Custom Checks**: Extensible check system for project-specific rules

## Platform Integration

Credo enforces code quality standards in the CI/CD pipeline.

```elixir
# .credo.exs configuration
%{
  configs: [
    %{
      name: "default",
      strict: true,
      color: true,
      checks: %{
        enabled: [
          {Credo.Check.Design.AliasUsage, priority: :high},
          {Credo.Check.Readability.MaxLineLength, max_length: 100},
          {Credo.Check.Refactor.CyclomaticComplexity, max_complexity: 10},
          {Credo.Check.Warning.LazyLogging, false}
        ]
      }
    }
  ]
}
```

## Configuration

```bash
# Running Credo in the platform
mix credo --strict              # Full analysis
mix credo --strict --format json # JSON output for CI
mix credo suggest              # Show improvement suggestions
mix credo explain Credo.Check.Design.AliasUsage  # Explain a check
```

## Related Technologies

- [Dialyzer](@/technologies/dialyzer.md) - Type-level static analysis
- [Mix](@/technologies/mix.md) - Build tool integration
- [ExUnit](@/technologies/exunit.md) - Runtime testing complement

## Related Apps

- All 90 Prismatic Platform applications enforce Credo strict mode
