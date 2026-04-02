defmodule PrismaticWeb.GlossaryBenchmark do
  @moduledoc """
  Benchee performance benchmarks for glossary system operations.

  Validates term lookup, search, filtering, and related term assembly
  meet performance budgets (sub-10ms for lookups, sub-50ms for search).

  Run with: mix run apps/prismatic_web/test/benchmarks/glossary_benchmark.exs
  """

  Application.ensure_all_started(:prismatic)

  IO.puts("""

  ======================================================================
    GLOSSARY SYSTEM PERFORMANCE BENCHMARK
    Budget: 10ms single lookup | 50ms search | 100ms filter+paginate
    Terms: #{Prismatic.Glossary.TermRegistry.count() |> elem(1)} registered
  ======================================================================
  """)

  # Warm up the registry
  {:ok, _} = Prismatic.Glossary.TermRegistry.get_statistics()

  sample_slugs = [
    "agent",
    "supervisor",
    "genserver",
    "ets",
    "telemetry",
    "osint",
    "mutation-testing",
    "property-based-testing",
    "actor-model",
    "circuit-breaker"
  ]

  existing_slugs =
    case Prismatic.Glossary.TermRegistry.list_terms() do
      {:ok, terms} -> Enum.take(Enum.map(terms, & &1.id), 20)
      _ -> sample_slugs
    end

  IO.puts("  Using #{length(existing_slugs)} sample terms for benchmarks\n")

  Benchee.run(
    %{
      "single_term_lookup" => fn ->
        slug = Enum.random(existing_slugs)
        Prismatic.Glossary.TermRegistry.get_term(slug)
      end,
      "term_not_found" => fn ->
        Prismatic.Glossary.TermRegistry.get_term("nonexistent-term-slug-xyz")
      end,
      "list_all_terms" => fn ->
        Prismatic.Glossary.TermRegistry.list_terms()
      end,
      "search_terms_short" => fn ->
        Prismatic.Glossary.TermRegistry.search_terms("agent")
      end,
      "search_terms_complex" => fn ->
        Prismatic.Glossary.TermRegistry.search_terms("property based testing")
      end,
      "filter_by_category" => fn ->
        Prismatic.Glossary.TermRegistry.filter_terms(%{category: "security"})
      end,
      "filter_with_pagination" => fn ->
        Prismatic.Glossary.TermRegistry.filter_terms(%{
          category: "elixir",
          page: 1,
          per_page: 20
        })
      end,
      "get_statistics" => fn ->
        Prismatic.Glossary.TermRegistry.get_statistics()
      end,
      "health_check" => fn ->
        Prismatic.Glossary.TermRegistry.health_check()
      end,
      "batch_lookup_10" => fn ->
        Enum.map(Enum.take(existing_slugs, 10), fn slug ->
          Prismatic.Glossary.TermRegistry.get_term(slug)
        end)
      end
    },
    time: 3,
    warmup: 1,
    memory_time: 2,
    reduction_time: 1,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true},
      {Benchee.Formatters.HTML, file: "benchmarks/output/glossary_benchmark.html", auto_open: false}
    ],
    print: [
      benchmarking: true,
      configuration: true
    ]
  )

  IO.puts("""

  ======================================================================
    GLOSSARY BENCHMARK COMPLETE
    Performance Budgets:
      Single lookup:    < 1ms   (ETS direct)
      Search:           < 10ms  (ETS word index)
      Filter+paginate:  < 20ms  (ETS scan + sort)
      Statistics:       < 5ms   (ETS aggregate)
      Health check:     < 1ms   (process alive check)
  ======================================================================
  """)
end
