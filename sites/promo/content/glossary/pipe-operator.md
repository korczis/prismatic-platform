+++
title = "Pipe Operator"
weight = 13
[extra]
category = "technology"
description = "Elixir operator (|>) passing the result of one expression as the first argument to the next"
related_terms = ["pure-function", "pattern-matching", "immutability", "data-pipeline", "ecto", "pipe-operator"]
+++

## Definition

The pipe operator (`|>`) is an Elixir syntactic feature that passes the result of the expression on its left as the first argument to the function on its right. It transforms deeply nested function calls into readable, top-to-bottom data transformation pipelines. Rather than writing `output(transform(validate(parse(input))))` -- which must be read inside-out to understand data flow -- the pipe operator lets developers write `input |> parse() |> validate() |> transform() |> output()`, where data flow reads naturally from top to bottom, left to right.

The pipe operator embodies the functional programming principle of transformation over mutation. Instead of modifying data in place through sequential imperative statements, piped code expresses computation as a series of pure transformations applied to [immutable](@/glossary/immutability.md) data. Each function in a pipe chain receives data, produces new data, and passes it forward. There are no side channels, no hidden state modifications, and no implicit dependencies between pipeline stages. This makes pipe chains inherently transparent: the data entering each stage and the data leaving it are both visible in the code structure.

Beyond readability, the pipe operator has deep architectural implications. It encourages developers to design functions with a consistent "data-first" argument convention (the primary data structure is always the first argument), to keep functions small and focused on a single transformation, and to compose complex behavior from simple building blocks. In Elixir codebases, the pipe operator is not merely a convenience -- it is the primary code organization pattern, influencing how modules are designed, how APIs are structured, and how developers think about data flow through the system.

## Syntax and Mechanics

The pipe operator has simple semantics: `x |> f(y, z)` is rewritten by the compiler to `f(x, y, z)`. The left-hand expression becomes the first argument to the right-hand function:

```elixir
# These are equivalent:
String.trim(String.downcase(String.replace(input, "\n", " ")))

input
|> String.replace("\n", " ")
|> String.downcase()
|> String.trim()

# Multi-stage pipeline with named steps
defmodule DomainNormalizer do
  @spec normalize(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def normalize(domain) do
    domain
    |> String.trim()
    |> String.downcase()
    |> strip_protocol()
    |> strip_trailing_dot()
    |> strip_port()
    |> validate_format()
  end

  defp strip_protocol("http://" <> rest), do: rest
  defp strip_protocol("https://" <> rest), do: rest
  defp strip_protocol(domain), do: domain

  defp strip_trailing_dot(domain), do: String.trim_trailing(domain, ".")

  defp strip_port(domain) do
    case String.split(domain, ":") do
      [host, _port] -> host
      [host] -> host
    end
  end

  defp validate_format(domain) do
    if String.match?(domain, ~r/^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*$/),
      do: {:ok, domain},
      else: {:error, "Invalid domain format: #{domain}"}
  end
end
```

## Pipeline Design Patterns

### Data Transformation Pipeline

The most common pattern chains pure transformation functions:

```elixir
defmodule SecurityAssessment do
  def assess(raw_scan_data) do
    raw_scan_data
    |> parse_scan_results()
    |> classify_vulnerabilities()
    |> calculate_risk_scores()
    |> apply_compensating_controls()
    |> aggregate_by_severity()
    |> generate_rating()
  end
end
```

### Pipeline with Error Handling

Pipes combine with `with` expressions for error-aware pipelines:

```elixir
defmodule AssetDiscovery do
  def discover(domain) do
    with {:ok, dns_records} <- resolve_dns(domain),
         {:ok, certificates} <- fetch_certificates(domain),
         {:ok, subdomains} <- enumerate_subdomains(domain) do
      assets =
        %{dns: dns_records, certs: certificates, subdomains: subdomains}
        |> merge_asset_data()
        |> deduplicate()
        |> enrich_metadata()
        |> sort_by_risk()

      {:ok, assets}
    end
  end
end
```

### Enum/Stream Pipeline

Pipes integrate naturally with Elixir's collection processing:

```elixir
defmodule QualityAnalyzer do
  def analyze_violations(codebase_path) do
    codebase_path
    |> list_source_files()
    |> Stream.map(&parse_file/1)
    |> Stream.flat_map(&extract_violations/1)
    |> Stream.filter(&above_severity_threshold?/1)
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, violations} ->
      {category, %{count: length(violations), severity: max_severity(violations)}}
    end)
    |> Map.new()
  end
end
```

## The Data-First Convention

The pipe operator works because Elixir follows a consistent convention: the primary data structure is always the first argument to a function. This convention pervades the standard library and the broader ecosystem:

| Module | Convention | Example |
|--------|-----------|---------|
| **String** | String is first arg | `String.downcase(str)` |
| **Enum** | Enumerable is first arg | `Enum.map(list, fun)` |
| **Map** | Map is first arg | `Map.put(map, key, val)` |
| **Ecto.Changeset** | Changeset is first arg | `Changeset.validate_required(cs, fields)` |
| **Ecto.Query** | Query is first arg | `Query.where(query, expr)` |
| **Plug.Conn** | Conn is first arg | `Conn.put_resp_header(conn, k, v)` |
| **Phoenix.Socket** | Socket is first arg | `Socket.assign(socket, key, val)` |

This consistency means that virtually any function in the Elixir ecosystem can participate in a pipe chain without wrapper functions or argument reordering.

## Context in Prismatic

The pipe operator is the dominant code style across the Prismatic Platform's 6,652 source files. It appears in virtually every module and serves as the primary means of expressing data flow:

- **Quality Gate Pipelines**: Validation chains: `code |> compile_check() |> credo_check() |> dialyzer_check() |> typespec_check()`. Each check is a [pure function](@/glossary/pure-function.md) that produces a report without side effects.
- **Storage Adapter Chains**: Data normalization before persistence: `raw_data |> validate() |> normalize() |> encode() |> store()`.
- **OSINT Processing**: Intelligence data flows through transformation pipelines: `raw_intel |> parse() |> deduplicate() |> correlate() |> score() |> classify()`.
- **Security Rating Calculations**: The [Perimeter](@/glossary/easm.md) module computes ratings through piped scoring functions: `asset_data |> vulnerability_score() |> config_score() |> patch_score() |> combine() |> grade()`.
- **[Ecto](@/glossary/ecto.md) Query Building**: Database queries are built through pipe chains: `Asset |> where(type: :domain) |> order_by(:score) |> limit(100) |> Repo.all()`.
- **Phoenix Request Handling**: HTTP request processing flows through [plug](@/glossary/plug.md) pipelines composed with pipes.
- **[Broadway](@/glossary/broadway.md) Message Processing**: Data pipeline stages use pipes for message transformation within each processing stage.

## Pipe Operator vs. Alternatives

| Approach | Pipe Operator (Elixir) | Method Chaining (OOP) | Nested Calls (Functional) | Imperative Sequence |
|----------|----------------------|----------------------|--------------------------|-------------------|
| **Syntax** | `x \|> f() \|> g()` | `x.f().g()` | `g(f(x))` | `a = f(x); b = g(a)` |
| **Data Flow** | Top to bottom | Left to right | Inside out | Top to bottom |
| **Coupling** | Functions are independent | Methods tied to object | Functions are independent | Variables couple steps |
| **Adding Steps** | Insert a line | Chain another method | Wrap another call | Add variable + call |
| **Removing Steps** | Delete a line | Remove from chain | Unwrap a call | Delete variable + call |
| **Reusability** | Any function with matching first arg | Only methods on the type | Any matching function | Any function |

## Anti-Patterns and Best Practices

| Anti-Pattern | Problem | Better Approach |
|-------------|---------|----------------|
| **Single-function pipe** | `x \|> f()` adds noise | Just write `f(x)` |
| **Side effects in pipe** | `data \|> IO.inspect() \|> process()` hides side effects | Use `tap/2` for debugging: `data \|> tap(&IO.inspect/1) \|> process()` |
| **Pipe to anonymous fn** | `x \|> (fn y -> y + 1 end).()` is hard to read | Extract to named function |
| **Inconsistent first arg** | Function where data is not first arg breaks pipes | Wrap with `then/2`: `x \|> then(&f(&1, opts))` |
| **Over-long pipelines** | 15+ stages become hard to follow | Split into named sub-pipelines |
| **Pattern match in pipe** | Cannot pattern match pipe results directly | Use `then/2` or `tap/2` for intermediate checks |

## Credo Enforcement

The Prismatic Platform's [Credo](@/glossary/clean-run.md) configuration enforces consistent pipe operator usage:

```elixir
# Credo check: Prefer pipe chains over nested function calls
# When more than one function call is nested, Credo suggests using pipes

# Triggers Credo warning:
result = Enum.map(Enum.filter(list, &active?/1), &transform/1)

# Credo-compliant:
result =
  list
  |> Enum.filter(&active?/1)
  |> Enum.map(&transform/1)
```

## Relationship to Functional Composition

The pipe operator is Elixir's approach to function composition -- combining simple functions into complex behavior. While some functional languages provide a dedicated composition operator (e.g., Haskell's `.`), Elixir's pipe operator achieves the same goal with the added benefit of explicit data flow visibility:

```elixir
# Function composition through pipes
defmodule CompliancePipeline do
  # Each stage is a small, testable, pure function
  # The pipeline composes them into complex behavior
  def assess(domain) do
    domain
    |> discover_assets()           # Asset discovery
    |> scan_vulnerabilities()       # Vulnerability scanning
    |> check_configurations()       # Configuration audit
    |> evaluate_nis2_compliance()   # NIS2 directive checks
    |> evaluate_zkb_compliance()    # ZKB 264/2025 checks
    |> calculate_composite_score()  # Weighted scoring
    |> assign_grade()               # A-F grading
    |> format_report()              # Report generation
  end
end
```

## Related Terms

- [Pure Function](@/glossary/pure-function.md) - Functions composed through pipe chains must be pure for predictable behavior
- [Pattern Matching](@/glossary/pattern-matching.md) - Complementary technique for handling pipeline outputs
- [Immutability](@/glossary/immutability.md) - Pipe chains transform immutable data without mutation
- [Data Pipeline](@/glossary/data-pipeline.md) - Architectural pattern embodied by pipe operator usage
- [Ecto](@/glossary/ecto.md) - Database library with pipe-friendly query building API
- [Broadway](@/glossary/broadway.md) - Data processing pipeline using pipe-style stage composition
- [GenStage](@/glossary/genstage.md) - Producer-consumer pipeline stages composed through pipes
- [Stream Processing](@/glossary/stream-processing.md) - Lazy evaluation pipelines using pipe operator with Stream module
- [Plug](@/glossary/plug.md) - HTTP middleware composed through pipe-style function chains
- [ETL](@/glossary/etl.md) - Extract-Transform-Load patterns implemented as pipe chains

## See Also

- [Technologies](@/technologies/_index.md) - Elixir language features and idioms
- [Architecture](@/architecture/_index.md) - Pipeline-oriented design patterns
- [Capabilities](@/capabilities/_index.md) - Platform capabilities built through function composition

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)