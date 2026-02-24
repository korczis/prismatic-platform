+++
title = "Backward Compatibility"
weight = 50
[extra]
description = "The property of a system, protocol, or API that enables newer versions to interoperate with inputs, data, or interfaces designed for older versions without modification"
category = "architecture"
related_terms = ["api-versioning", "contract", "configuration", "compile-time", "binary", "compliance"]
tags = ["glossary", "backward-compatibility", "compatibility", "api", "versioning", "migration", "evolution", "beam"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "8 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Backward compatibility ensures platform evolution does not break existing integrations -- though the Prismatic Platform prefers clean breaks over compatibility shims when explicitly authorized"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["backward compatibility", "backwards compatible", "API compatibility", "breaking changes", "migration", "deprecation", "semver", "interoperability", "version compatibility"]
image = "/images/sections/glossary.png"
image_alt = "Backward Compatibility - Prismatic Platform"
word_count = 880
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

Backward compatibility (also written as "backwards compatibility") is the property of a system where newer versions can accept and correctly process inputs, data formats, or API calls designed for older versions. A backward-compatible change preserves existing behavior while adding new capabilities. Breaking backward compatibility forces all consumers to update simultaneously, which is costly and risky in distributed systems with multiple integration partners.

In the Prismatic Platform, backward compatibility is deliberately NOT the default posture. The platform prefers clean breaks over compatibility shims, prioritizing code clarity and avoiding the accumulation of legacy compatibility layers. This is enforced by user directive.

## Technical Deep Dive

### Compatibility Matrix

| Change Type | Backward Compatible? | Example |
|-------------|---------------------|---------|
| Add new field to response | Yes | Adding `created_at` to API response |
| Add new optional parameter | Yes | New optional `?limit=` query param |
| Remove field from response | NO | Removing `legacy_id` field |
| Change field type | NO | Changing `count` from integer to string |
| Rename endpoint | NO | `/api/v1/users` → `/api/v1/accounts` |
| Add new endpoint | Yes | Adding `/api/v1/reports` |
| Change error format | NO | Restructuring error response envelope |

### Clean Break vs. Compatibility Shim

| Approach | Pros | Cons | Prismatic Preference |
|----------|------|------|---------------------|
| **Clean break** | No legacy code, clear contracts | Forces consumer updates | Preferred |
| **Compatibility shim** | No consumer impact | Code complexity, tech debt | Avoided |
| **Version gate** | Controlled migration | Dual maintenance | Used for APIs |

## Architecture and Implementation

```elixir
defmodule PrismaticAPI.CompatibilityGuard do
  @moduledoc """
  Guards API endpoints against accidental backward-incompatible changes.
  Used in development and CI to detect breaking changes before release.
  """

  @type change_analysis :: %{
          breaking_changes: [String.t()],
          additive_changes: [String.t()],
          is_backward_compatible: boolean()
        }

  @spec analyze_changes(map(), map()) :: change_analysis()
  def analyze_changes(old_schema, new_schema) do
    removed_fields = Map.keys(old_schema) -- Map.keys(new_schema)
    added_fields = Map.keys(new_schema) -- Map.keys(old_schema)

    type_changes =
      old_schema
      |> Enum.filter(fn {key, type} ->
        Map.has_key?(new_schema, key) and Map.get(new_schema, key) != type
      end)
      |> Enum.map(fn {key, _} -> "Type changed for field: #{key}" end)

    breaking = Enum.map(removed_fields, &"Removed field: #{&1}") ++ type_changes

    %{
      breaking_changes: breaking,
      additive_changes: Enum.map(added_fields, &"Added field: #{&1}"),
      is_backward_compatible: Enum.empty?(breaking)
    }
  end
end
```

## Usage in Prismatic Platform

- **API Gateway**: URL path versioning (`/api/v1/`) provides explicit version boundaries
- **Storage Adapters**: Contract test suites ensure adapter interface stability
- **OSINT Tools**: Tool configurations maintain consistent input/output schemas
- **Quality DNA**: Schema versioning for quality state documents
- **Ecto Migrations**: Database schema changes through versioned, reversible migrations

## Code Examples

### Migration-Based Schema Evolution

```elixir
defmodule PrismaticDd.Repo.Migrations.AddEntityAttributes do
  @moduledoc """
  Additive migration that preserves backward compatibility.
  Adds new columns without modifying existing ones.
  """
  use Ecto.Migration

  def change do
    alter table(:dd_entities) do
      add :risk_score, :float, default: nil
      add :last_verified_at, :utc_datetime_usec, default: nil
    end

    create index(:dd_entities, [:risk_score])
  end
end
```

## Best Practices

1. **Default to clean breaks**: Unless external consumers depend on the interface, prefer removing old code entirely over maintaining compatibility layers.

2. **Version external APIs**: Use URL path versioning for APIs consumed by external systems. Internal APIs can break freely.

3. **Use Ecto migrations for schema changes**: Database changes must always go through versioned, reversible migrations.

4. **Document breaking changes**: Every breaking change must be documented in release notes with migration instructions.

5. **Test both old and new behavior during transitions**: When maintaining temporary compatibility, test that both old and new consumers work.

6. **Set deprecation timelines**: If you must deprecate rather than remove, set a concrete removal date and enforce it.

## Related Terms

- [API Versioning](@/glossary/api-versioning.md) -- version management enabling controlled compatibility
- **Contract** -- formal agreements between API provider and consumer
- **Configuration** -- version-aware configuration management
- **Compile-time** -- compile-time checks for compatibility

## See Also

- [Semantic Versioning](https://semver.org/) -- versioning standard for compatibility signaling
- [Prismatic API](@/glossary/prismatic-api.md) -- platform REST gateway with versioning

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
