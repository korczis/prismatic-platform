+++
title = "Mark"
weight = 50
[extra]
description = "In mutation testing, a Mark is a syntactic location in source code identified as a candidate for mutation, representing a specific code construct (operator, literal, branch) that a mutation engine will systematically alter to test suite effectiveness"
category = "quality"
related_terms = ["mutant", "mutation", "mutation-testing", "killed-survived", "mutation-score"]
tags = ["glossary", "mark", "mutation-testing", "code-location", "test-quality", "syntactic-target"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "10 min"
difficulty = "intermediate"
quality_score = 82
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Marks identify the precise syntactic locations in source code where mutation operators will introduce changes, forming the basis for systematic mutation testing coverage"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["mark", "mutation mark", "mutation target", "syntactic location", "code mutation point", "mutation candidate", "test target"]
image = "/images/sections/glossary.png"
image_alt = "Mark - Prismatic Platform"
word_count = 850
see_also = ["capabilities", "quality-floor", "architecture"]
+++

## Definition

In mutation testing, a Mark is a specific syntactic location in source code that a mutation engine identifies as a candidate for modification. Each mark represents a code construct -- an arithmetic operator, comparison operator, boolean literal, return value, function call, or conditional branch -- that can be systematically altered by one or more mutation operators to produce mutants. The set of all marks in a codebase defines the mutation testing surface: the total number of code points that can be tested for adequate verification by the test suite.

Marks are distinct from mutants: a single mark may produce multiple mutants (e.g., a `+` operator mark produces mutants for `-`, `*`, and `/` replacements). The mark is the location; the mutant is the specific alteration at that location. Understanding this distinction is important for interpreting mutation testing reports: high mark coverage with low kill rates indicates that tests reach the code but do not verify its behavior thoroughly.

## Technical Deep Dive

Mark identification operates on the Abstract Syntax Tree (AST) of the source code. The mutation engine traverses the AST and applies pattern matching rules to identify nodes eligible for mutation. In Elixir, the AST is accessible via `Macro.prewalk/3` and `Code.string_to_quoted/1`, making mark identification straightforward. Common mark categories include:

Arithmetic operators (`+`, `-`, `*`, `/`) -- each produces N-1 mutants where N is the number of operators in the category. Comparison operators (`>`, `>=`, `<`, `<=`, `==`, `!=`) -- boundary mutations are particularly effective at finding off-by-one errors. Boolean literals (`true`/`false`) -- negation reveals dead code and untested branches. Pattern match clauses -- reordering or removing clauses tests exhaustiveness. Guard expressions -- weakening guards (`when x > 0` to `when true`) tests guard necessity.

Mark density varies by code type: business logic modules have high mark density (many operators, conditionals, and branching), while data structure modules have low density (mostly struct definitions and accessors). Mutation testing tools use mark density to estimate testing effort and prioritize high-density modules.

## Usage in Prismatic Platform

The Prismatic Platform's quality infrastructure identifies marks across all 115 umbrella apps using AST analysis. The Quality Floor Guardian tracks mark counts per module as a complexity indicator -- modules with high mark counts relative to their test coverage are flagged for additional testing. The platform's zero-QDP policy ensures that every mark in business-critical modules has at least one mutant that the test suite kills.

For the OSINT tool adapters, marks concentrate in the response parsing and validation logic where incorrect operator usage (e.g., `>=` vs `>` in confidence threshold comparison) could produce subtly wrong intelligence results. The Academy knowledge check evaluation code has marks at every score comparison point, ensuring that grading logic is thoroughly verified through mutation testing.

## Code Examples

```elixir
defmodule PrismaticSafety.MutationEngine.MarkIdentifier do
  @moduledoc "Identifies mutation marks in Elixir AST."

  @type mark :: %{
    file: String.t(),
    line: pos_integer(),
    column: pos_integer(),
    node_type: atom(),
    original: term(),
    operators: list(atom())
  }

  @arithmetic_ops [:+, :-, :*, :/]
  @comparison_ops [:>, :>=, :<, :<=, :==, :!=]

  @spec identify_marks(String.t()) :: {:ok, list(mark())} | {:error, term()}
  def identify_marks(source_code) do
    case Code.string_to_quoted(source_code, columns: true) do
      {:ok, ast} ->
        marks = collect_marks(ast, [])
        {:ok, Enum.reverse(marks)}

      {:error, _} = error ->
        error
    end
  end

  defp collect_marks(ast, acc) do
    Macro.prewalk(ast, acc, fn
      {op, meta, [_left, _right]} = node, marks when op in @arithmetic_ops ->
        mark = %{
          line: meta[:line],
          column: meta[:column],
          node_type: :arithmetic,
          original: op,
          operators: @arithmetic_ops -- [op]
        }
        {node, [mark | marks]}

      {op, meta, [_left, _right]} = node, marks when op in @comparison_ops ->
        mark = %{
          line: meta[:line],
          column: meta[:column],
          node_type: :comparison,
          original: op,
          operators: @comparison_ops -- [op]
        }
        {node, [mark | marks]}

      node, marks ->
        {node, marks}
    end)
    |> elem(1)
  end
end
```

## Best Practices

Focus mutation testing on modules with high mark density and high business impact first -- not all marks carry equal risk. Track mark counts as a complexity metric alongside cyclomatic complexity. Filter equivalent marks (code locations where all possible mutations produce semantically identical behavior) to avoid inflating survived mutant counts. Use mark-to-test mapping to identify which tests cover which marks, enabling targeted test improvement. Integrate mark identification into the pre-commit pipeline to detect new untested marks introduced by code changes. Document modules with intentionally uncovered marks (e.g., performance-only code paths) with explicit justification.

## Related Terms

- **Mutant** -- the altered code produced from a mark
- **Mutation** -- the specific change applied at a mark location
- **Mutation Testing** -- the methodology using marks for test quality assessment
- [Killed/Survived](@/glossary/killed-survived.md) -- outcome classification of mutants from marks

## See Also

- [Capabilities](/capabilities/) -- quality assurance capabilities
- [Architecture](/architecture/) -- testing architecture patterns

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
