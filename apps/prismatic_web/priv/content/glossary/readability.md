+++
title = "Readability"
weight = 50

[extra]
description = "A measure of how easily code can be understood by developers, encompassing naming conventions, structure, documentation, and adherence to idiomatic patterns."
category = "quality"
related_terms = ["static-analysis", "refactoring", "credo", "test-suite", "typespec"]
tags = ["readability", "code-quality", "maintainability", "elixir", "credo", "naming", "documentation"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Readability is enforced through Credo strict mode, consistent naming conventions, and the NO MERCY doctrine requiring production-quality code from the first line."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Readability", "code quality", "maintainability", "Credo", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Readability - Prismatic Platform"
word_count = 870
see_also = ["capabilities", "architecture"]
+++

## Definition

**Readability** refers to the ease with which a developer can comprehend code's purpose, logic, and behavior. Readable code communicates intent clearly through meaningful names, consistent structure, appropriate abstractions, and sufficient documentation. In the Prismatic Platform, readability is not optional -- it is enforced through automated tooling (Credo strict mode), naming conventions, and the NO MERCY doctrine that rejects code requiring excessive mental effort to understand.

Readability differs from mere syntactic correctness. Code can compile and pass all tests while being nearly impossible for a human to maintain. The cost of unreadable code compounds over time: every developer who reads it spends cognitive resources parsing intent instead of solving problems. In a 2.8M LOC codebase with 115 umbrella apps, readability is a survival requirement.

## Technical Deep Dive

Readability encompasses several measurable dimensions. **Naming clarity** ensures variables, functions, and modules convey their purpose without requiring context lookup. **Structural consistency** means similar operations look similar across the codebase. **Cognitive complexity** measures how many mental branches a reader must track through nested conditions, callbacks, and indirection. **Documentation density** tracks the ratio of explanatory comments to code volume.

Credo, Elixir's static analysis tool, evaluates readability through checks including module documentation presence, function complexity, nesting depth, parameter count, and naming conventions. Prismatic Platform runs Credo in `--strict` mode, which flags readability issues that the default mode ignores.

The platform's forbidden patterns system also targets readability: names like `Manager`, `Handler`, `Utils`, and `Helper` are blocked because they are semantically empty -- they describe what something does syntactically rather than what domain concept it represents.

## Usage in Prismatic Platform

Every module in Prismatic Platform must include `@moduledoc` and every public function must include `@doc` and `@spec`. The pre-commit hook (Phase 4) verifies these requirements. The forbidden patterns system (Phase 8) catches readability anti-patterns including placeholder comments, TODO/FIXME markers, and generic naming.

The Quality Floor Guardian monitors readability metrics across sessions and blocks commits when readability standards regress. The 100/100 quality score requires zero Credo violations across all 13 quality domains.

## Code Examples

```elixir
# Poor readability - what does this do?
defmodule Handler do
  def process(d, o) do
    if d != nil && length(d) > 0 do
      Enum.reduce(d, %{}, fn x, acc ->
        if Map.has_key?(acc, x.t) do
          Map.update!(acc, x.t, &(&1 ++ [x]))
        else
          Map.put(acc, x.t, [x])
        end
      end)
    else
      %{}
    end
  end
end

# Prismatic Platform standard - clear intent
defmodule PrismaticOsintCore.ToolGrouper do
  @moduledoc """
  Groups OSINT tools by category for dashboard rendering.
  """

  alias PrismaticOsintCore.ToolRegistry

  @spec group_by_category(list(ToolRegistry.tool_config())) :: %{atom() => list(ToolRegistry.tool_config())}
  def group_by_category(tools) when is_list(tools) do
    Enum.group_by(tools, & &1.category)
  end

  def group_by_category([]), do: %{}
end
```

## Best Practices

1. **Name for the domain, not the implementation** -- `EntityResolver` over `DataHandler`, `SignalCorrelator` over `ProcessingUtils`.
2. **Limit function bodies to 15 lines** -- if a function exceeds this, extract named subfunctions that document each step.
3. **Use pattern matching for clarity** -- multiple function heads with pattern-matched arguments are more readable than conditional branches.
4. **Write `@moduledoc` first** -- forces you to articulate the module's purpose before writing implementation.
5. **Prefer explicit over clever** -- a three-line `Enum.reduce` is more readable than a one-line comprehension with nested guards.

## Related Terms

- [Static Analysis](@/glossary/static-analysis.md) -- automated tooling that catches readability issues
- [Refactoring](@/glossary/refactoring.md) -- improving readability without changing behavior
- **Test Suite** -- tests that serve as executable documentation
- **Success Typing** -- Dialyzer's type checking improves readability through specs

## See Also

- [Quality Gates](/capabilities/) -- automated readability enforcement
- [Elixir Best Practices](/architecture/) -- platform coding standards

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
