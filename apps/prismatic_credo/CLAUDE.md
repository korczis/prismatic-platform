# CLAUDE.md - Prismatic Credo

## Overview

`prismatic_credo` provides custom Credo checks specific to the Prismatic Platform, enforcing project-specific coding standards and best practices.

## Purpose

- **Custom Checks** - Platform-specific code quality rules
- **Style Enforcement** - Consistent coding patterns
- **Best Practices** - Enforce architectural guidelines
- **CI Integration** - Automated quality gates

## Custom Checks

| Check | Purpose |
|-------|---------|
| `StorageTraitUsage` | Ensure proper storage trait implementation |
| `AgentBehaviour` | Validate agent module structure |
| `TelemetryEvents` | Check telemetry event naming |
| `ConfigValidation` | Verify configuration patterns |

## Usage

```bash
# Run all Credo checks including custom
mix credo --strict

# Run only Prismatic checks
mix credo --checks-with-tag prismatic
```

## Adding Custom Checks

```elixir
defmodule PrismaticCredo.Check.CustomCheck do
  use Credo.Check,
    base_priority: :high,
    category: :warning,
    tags: [:prismatic]

  def run(%SourceFile{} = source_file, params) do
    # Check implementation
  end
end
```

## Dependencies

- `credo` - Code analysis framework

## Configuration

```elixir
# .credo.exs
%{
  configs: [
    %{
      name: "default",
      checks: [
        {PrismaticCredo.Check.StorageTraitUsage, []},
        {PrismaticCredo.Check.AgentBehaviour, []}
      ]
    }
  ]
}
```

## Testing

```bash
cd apps/prismatic_credo
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
