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

Credo is the code quality analysis tool that enforces consistent style, design, and readability standards across the Prismatic Platform's 13,000+ [Elixir](@/glossary/elixir.md) files. It performs static analysis to identify code smells, complexity issues, naming violations, and consistency problems -- ensuring that the platform's codebase maintains professional quality standards at scale.

The Prismatic Platform runs Credo in strict mode as a mandatory quality gate. Zero Credo warnings are tolerated -- every issue must be resolved before code can be merged. This enforcement is part of the platform's [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine and is checked in the pre-commit hook, the CI pipeline, and the quality gate system (`mix quality.gates`). The result is a uniformly clean, readable codebase that any developer can navigate and understand immediately.

Credo's checks cover design principles (function length, cyclomatic complexity, nesting depth), consistency (naming conventions, alias ordering, module structure), readability (pipe chain formatting, string interpolation, operator spacing), and refactoring opportunities (duplicated code, unused variables, unnecessary conditions). The platform extends Credo's default checks with custom rules specific to the Prismatic Platform's coding standards.

## Key Features

- **Strict Mode**: Maximum enforcement of all quality checks, used as the platform's default
- **Design Checks**: Function complexity, nesting depth, arity limits, and module cohesion analysis
- **Consistency Checks**: Naming conventions, alias ordering, module attribute placement, and import grouping
- **Readability Checks**: Pipe chain formatting, string interpolation preferences, and operator spacing
- **Refactoring Suggestions**: Unused variables, duplicated code patterns, and unnecessary conditions
- **Custom Checks**: Extensible check system for project-specific rules like forbidden naming patterns
- **Priority System**: Issues categorized by severity (high, normal, low) for focused remediation

## Platform Integration

Credo enforces code quality standards at multiple levels: in the developer's editor, in the pre-commit hook, and in the CI/CD pipeline.

```elixir
# .credo.exs - Prismatic Platform configuration
%{
  configs: [
    %{
      name: "default",
      strict: true,
      color: true,
      checks: %{
        enabled: [
          # Design checks
          {Credo.Check.Design.AliasUsage, priority: :high},
          {Credo.Check.Design.TagTODO, exit_status: 2},
          {Credo.Check.Design.TagFIXME, exit_status: 2},

          # Readability checks
          {Credo.Check.Readability.MaxLineLength, max_length: 100},
          {Credo.Check.Readability.ModuleDoc, []},
          {Credo.Check.Readability.StrictModuleLayout, []},

          # Refactoring checks
          {Credo.Check.Refactor.CyclomaticComplexity, max_complexity: 10},
          {Credo.Check.Refactor.Nesting, max_nesting: 3},
          {Credo.Check.Refactor.FunctionArity, max_arity: 5},

          # Warning checks
          {Credo.Check.Warning.LazyLogging, false},
          {Credo.Check.Warning.UnsafeToAtom, []},
          {Credo.Check.Warning.ApplicationConfigInModuleAttribute, []}
        ],
        disabled: [
          # Disabled with justification
          {Credo.Check.Readability.AliasOrder, false}  # Conflicts with grouping by domain
        ]
      }
    }
  ]
}
```

The pre-commit hook runs Credo on changed files before allowing a commit:

```bash
# .githooks/pre-commit excerpt
CHANGED_EX_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep '\.exs\?$')
if [ -n "$CHANGED_EX_FILES" ]; then
  mix credo --strict $CHANGED_EX_FILES
  if [ $? -ne 0 ]; then
    echo "Credo violations found. Fix before committing."
    exit 1
  fi
fi
```

## Configuration

Credo is run through [Mix](@/glossary/mix.md) with various output formats for different contexts.

```bash
# Developer workflow
mix credo --strict                       # Full analysis with strict enforcement
mix credo --strict --format json         # JSON output for CI pipeline parsing
mix credo suggest                        # Show improvement suggestions with explanations
mix credo explain Credo.Check.Design.AliasUsage  # Detailed explanation of a specific check

# CI/CD pipeline
mix credo --strict --format flycheck     # Machine-readable output for automated checks
mix credo --strict --min-priority=high   # Only high-priority issues (fast gate)
```

## Best Practices

- **Run in strict mode always** -- the platform's zero-tolerance policy means strict mode is the only accepted mode
- **Fix issues immediately** -- do not accumulate Credo debt; the pre-commit hook enforces this at commit time
- **Use `mix credo explain`** to understand unfamiliar checks -- every check has a detailed explanation with good and bad examples
- **Keep cyclomatic complexity below 10** -- complex functions should be broken into smaller, composable functions
- **Follow `@moduledoc` convention** -- every public module must have documentation; Credo enforces this via `ModuleDoc` check
- **Integrate with your editor** -- most Elixir editors support inline Credo annotations via LSP or plugins

## Related Technologies

- [Dialyzer](@/technologies/dialyzer.md) - Type-level static analysis complementing Credo's style analysis
- [Mix](@/technologies/mix.md) - Build tool that runs Credo as a task
- [ExUnit](@/technologies/exunit.md) - Runtime testing complement to static analysis
- [Git](@/technologies/git.md) - [Pre-commit hooks](@/glossary/pre-commit-hooks.md) that enforce Credo compliance

## Related Apps

- All 90 Prismatic Platform applications enforce Credo strict mode with zero violations
- [prismatic_safety](@/apps/prismatic-safety.md) - [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) that monitors Credo compliance
