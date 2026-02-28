+++
title = "Match Specification"
weight = 50
[extra]
description = "A Match Specification is an Erlang term that defines a pattern-matching and filtering program for ETS table lookups, trace operations, and message reception, compiled to efficient bytecode by the BEAM runtime for high-performance data selection"
category = "platform"
related_terms = ["named-table", "ordered-set", "process", "memory", "profiling"]
tags = ["glossary", "match-specification", "ets", "pattern-matching", "erlang", "beam", "performance", "data-selection"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "12 min"
difficulty = "advanced"
quality_score = 88
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Match specifications provide compiled pattern-matching programs that enable sub-millisecond filtering of millions of ETS records without copying data to the calling process"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["match specification", "match spec", "ETS select", "pattern matching", "Erlang match spec", "BEAM bytecode", "data filtering", "trace specification"]
image = "/images/sections/glossary.png"
image_alt = "Match Specification - Prismatic Platform"
word_count = 980
see_also = ["capabilities", "architecture", "performance-testing"]
+++

## Definition

A Match Specification (match spec) is a structured Erlang term that defines a mini-program for pattern matching, guard evaluation, and result construction. Used primarily with ETS (Erlang Term Storage) tables and the Erlang trace system, match specifications are compiled to efficient bytecode by the BEAM runtime, enabling complex data selection operations to execute inside the ETS table's memory space without copying unmatched records to the calling process. This zero-copy filtering is what makes ETS capable of handling millions of records with consistent sub-millisecond query performance.

A match specification is a list of match clauses, each with the structure `{MatchPattern, Guards, ResultBody}` -- directly analogous to a function clause with pattern, guard, and return expression. The BEAM compiles this structure into a specialized bytecode program that executes within the ETS infrastructure, avoiding the overhead of generic function calls and term copying that would occur with manual iteration.

## Technical Deep Dive

Match specification syntax uses numbered variables (`:'$1'`, `:'$2'`, etc.) as placeholders that bind to tuple elements during matching. Guards use the same syntax as Erlang guard expressions but wrapped in tuples: `{:>, :'$2', 100}` instead of `$2 > 100`. The result body specifies what to return for matched entries: `[:'$1']` returns the first bound variable, `[:'$_']` returns the entire matched object.

The `Ex2ms` library (Elixir to Match Spec) provides an Elixir-friendly DSL that compiles Elixir syntax to match specs at compile time via macros, eliminating the need to write raw Erlang match spec terms. The macro `fun do {key, value} when value > threshold -> key end` produces the equivalent match spec `[{{:"$1", :"$2"}, [{:>, :"$2", threshold}], [:"$1"]}]`.

Match specs serve three distinct use cases: ETS data selection (`:ets.select/2`, `:ets.match/2`), trace filtering (`:erlang.trace_pattern/3`), and message reception (`:erlang.trace/3`). The compiled bytecode is the same across all use cases, but the execution context differs. For ETS, the bytecode runs inside the table's lock scope, meaning the lock is held only for the duration of pattern evaluation, not for copying unmatched data. This is why match spec queries on a million-row ETS table with 1% match rate are approximately 100x faster than full-table scan followed by filter.

The `ets:fun2ms/1` parse transform (Erlang) and `Ex2ms.fun/1` macro (Elixir) validate match spec correctness at compile time, catching invalid guard expressions and binding errors before runtime.

## Usage in Prismatic Platform

The Prismatic Platform's ETS-backed registries (ToolRegistry, TopicRegistry, SourceRegistry) use match specifications extensively. The OSINT ToolRegistry uses match specs to filter tools by category, API style, and authentication requirements in a single atomic ETS operation. Instead of fetching all 127 tools and filtering in Elixir, a match spec query selects only matching tools inside ETS, returning minimal result sets with sub-millisecond latency.

The Quality Floor Guardian uses match specs to scan quality metric ETS tables for domains below threshold values -- a critical operation that runs during every pre-commit check. The agent pool manager uses match specs to find available agents by tier, domain, and current load, enabling efficient scheduling across 530 registered agents.

## Code Examples

```elixir
defmodule PrismaticOsintCore.ToolRegistry.Queries do
  @moduledoc "Match specification queries for the OSINT tool registry ETS table."

  import Ex2ms

  @spec tools_by_category(atom()) :: :ets.match_spec()
  def tools_by_category(category) do
    fun do
      {slug, config} when config.category == ^category ->
        {slug, config}
    end
  end

  @spec tools_requiring_auth() :: :ets.match_spec()
  def tools_requiring_auth do
    fun do
      {slug, config} when config.requires_auth == true ->
        {slug, config.name}
    end
  end

  @spec execute_query(atom(), :ets.match_spec()) :: list()
  def execute_query(table, match_spec) do
    :ets.select(table, match_spec)
  end
end

# Raw match spec for complex queries without Ex2ms
defmodule PrismaticSafety.QualityFloorGuardian.Queries do
  @moduledoc "Low-level match specs for quality metric ETS queries."

  @spec domains_below_threshold(non_neg_integer()) :: :ets.match_spec()
  def domains_below_threshold(threshold) do
    [
      {
        {:"$1", :"$2", :"$3"},           # Pattern: {domain, score, timestamp}
        [{:<, :"$2", threshold}],          # Guard: score < threshold
        [{{:"$1", :"$2"}}]                # Result: {domain, score}
      }
    ]
  end

  @spec select_below_threshold(atom(), non_neg_integer()) :: list({atom(), non_neg_integer()})
  def select_below_threshold(table, threshold) do
    :ets.select(table, domains_below_threshold(threshold))
  end
end
```

## Best Practices

Use `Ex2ms` for compile-time validated match specs instead of hand-writing raw Erlang terms. Prefer `:ets.select/2` with match specs over `:ets.match/2` for complex queries that need guard conditions. Profile match spec queries against alternatives (`:ets.foldl`, Enum.filter) to verify the performance benefit justifies the complexity. Keep match spec result bodies minimal -- return only the fields you need rather than `:'$_'` (entire object) to reduce copy volume. Use `:ets.select_count/2` instead of selecting and counting when you only need cardinality. Test match specs in isolation by running them against known test data before deploying in production query paths. Remember that match spec guards support a limited subset of Erlang expressions -- not all functions are allowed in guards.

## Related Terms

- **Named Table** -- ETS tables that match specs query against
- **Ordered Set** -- ETS table type supporting range queries with match specs
- **Process** -- BEAM processes that own ETS tables queried by match specs
- [Memory](@/glossary/memory.md) -- memory efficiency achieved through match spec zero-copy filtering
- **Profiling** -- trace-based profiling using match specifications

## See Also

- [Architecture](/architecture/) -- ETS and data access architecture
- [Capabilities](/capabilities/) -- high-performance query capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
