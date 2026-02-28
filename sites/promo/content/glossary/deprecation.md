+++
title = "Deprecation"
weight = 50

[extra]
description = "Formal process of marking software features, APIs, or modules as obsolete with a planned removal timeline, providing migration guidance while maintaining backward compatibility during the transition period."
category = "platform"
related_terms = ["api", "versioning", "deployment", "documentation", "elixir", "mix"]
tags = ["glossary", "deprecation", "api", "versioning", "lifecycle", "migration"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 82
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Elixir's @deprecated module attribute and compiler warnings provide first-class deprecation support, enabling the Prismatic Platform to evolve its 115-app umbrella without breaking downstream consumers."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Deprecation", "API", "versioning", "lifecycle", "glossary", "Prismatic Platform", "Elixir"]
image = "/images/sections/glossary.png"
image_alt = "Deprecation - Prismatic Platform"
word_count = 830
see_also = ["capabilities", "architecture", "apps"]
+++

## Definition

Deprecation is the formal process of marking software components (functions, modules, APIs, configuration options) as obsolete with a planned removal timeline. Deprecated components continue to function during a transition period but generate warnings to guide consumers toward replacement implementations. Effective deprecation balances the need for platform evolution with the responsibility to existing users, providing clear migration paths and sufficient transition time.

## Technical Deep Dive

Elixir provides first-class deprecation support through the `@deprecated` module attribute, which generates compiler warnings when deprecated functions are called.

| Deprecation Level | Mechanism | Visibility |
|------------------|-----------|------------|
| **Function** | `@deprecated "Use new_function/1 instead"` | Compiler warning |
| **Module** | `@deprecated "This module will be removed in v3.0"` | Compiler warning |
| **Mix Task** | Warning in task output | Runtime warning |
| **API Endpoint** | `Deprecation` HTTP header | HTTP response header |
| **Configuration** | Warning in Application.start | Boot-time warning |

## Usage in Prismatic Platform

```elixir
defmodule PrismaticStorage.LegacyAdapter do
  @moduledoc """
  Legacy storage adapter maintained for backward compatibility.
  All functions are deprecated in favor of PrismaticStorage.Core.

  This module will be removed in Prismatic Platform v4.0.
  """

  @deprecated "Use PrismaticStorage.Core.get/2 instead. Will be removed in v4.0"
  @spec fetch(String.t()) :: {:ok, term()} | {:error, :not_found}
  def fetch(key) do
    IO.warn("PrismaticStorage.LegacyAdapter.fetch/1 is deprecated, use PrismaticStorage.Core.get/2")
    PrismaticStorage.Core.get(key, [])
  end

  @deprecated "Use PrismaticStorage.Core.put/3 instead. Will be removed in v4.0"
  @spec store(String.t(), term()) :: :ok
  def store(key, value) do
    IO.warn("PrismaticStorage.LegacyAdapter.store/2 is deprecated, use PrismaticStorage.Core.put/3")
    case PrismaticStorage.Core.put(key, value, []) do
      {:ok, _} -> :ok
      {:error, reason} -> raise "Storage failed: #{inspect(reason)}"
    end
  end
end
```

## Code Examples

```elixir
defmodule Prismatic.Deprecation.Tracker do
  @moduledoc """
  Tracks deprecated function usage across the platform,
  generating reports for migration planning and deadline
  enforcement.
  """

  @type usage :: %{
    module: module(),
    function: atom(),
    arity: non_neg_integer(),
    callers: list({module(), atom(), non_neg_integer()}),
    removal_version: String.t(),
    replacement: String.t()
  }

  @spec scan_deprecations() :: {:ok, list(usage())}
  def scan_deprecations do
    deprecated =
      :code.all_loaded()
      |> Enum.filter(fn {mod, _} -> prismatic_module?(mod) end)
      |> Enum.flat_map(fn {mod, _} -> extract_deprecations(mod) end)

    {:ok, deprecated}
  end

  defp extract_deprecations(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, :elixir, _, _, _, docs} ->
        Enum.flat_map(docs, fn
          {{:function, name, arity}, _, _, _, %{deprecated: message}} ->
            [%{module: module, function: name, arity: arity,
               removal_version: extract_version(message),
               replacement: message, callers: []}]
          _ -> []
        end)
      _ -> []
    end
  end

  defp prismatic_module?(mod), do: mod |> Atom.to_string() |> String.starts_with?("Elixir.Prismatic")
  defp extract_version(message) do
    case Regex.run(~r/v(\d+\.\d+)/, message) do
      [_, version] -> version
      _ -> "unknown"
    end
  end
end
```

## Best Practices

1. **Always provide replacement guidance** -- the `@deprecated` message should specify exactly what to use instead.
2. **Set removal timelines** -- specify the version where removal will occur so consumers can plan migrations.
3. **Treat deprecation warnings as errors in CI** -- `--warnings-as-errors` ensures deprecated usage is addressed before merge.
4. **Maintain a deprecation changelog** -- document all deprecations with migration instructions in release notes.
5. **Deprecate before removing** -- never remove public API without at least one release cycle of deprecation warnings.

## Related Terms

- [Deployment](@/glossary/deployment.md) -- Release process where deprecation warnings surface
- [Documentation](@/glossary/documentation.md) -- Migration guides accompanying deprecation notices
- [Elixir](@/glossary/elixir.md) -- Language providing first-class deprecation support

## See Also

- [Architecture](@/architecture/_index.md) -- Platform evolution and API versioning strategies
- [Apps](@/apps/_index.md) -- Umbrella applications subject to deprecation lifecycle

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
