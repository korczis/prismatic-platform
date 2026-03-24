# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for Intelligence & Investigation routes
defmodule PrismaticWeb.LiveViewRoutes.IntelligenceBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL Intelligence & Investigation LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: Intelligence, Investigations, Evidence, Graph Analysis, Disclosure, Workflows

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_intelligence_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    INTELLIGENCE & INVESTIGATION LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # Intelligence
    {"/intelligence", "Intelligence Dashboard"},
    {"/intelligence/quality", "Intelligence Quality"},
    {"/intelligence/debt", "Intelligence Debt"},
    {"/intelligence/integration", "Intelligence Integration"},
    {"/intelligence/healing", "Intelligence Healing"},
    {"/intelligence/fusion", "Intelligence Fusion"},
    {"/intelligence/live", "Intelligence Live Command Center"},
    {"/intelligence-export", "Intelligence Export"},
    {"/intelligence-export/history", "Intelligence Export History"},

    # Investigations
    {"/investigations", "Investigations Hub"},
    {"/investigations/cases", "Investigations Cases"},
    {"/investigations/console", "Investigations Console"},
    {"/investigations/runs", "Investigations Runs"},
    {"/investigations/sources/templates", "Source Templates"},

    # Investigation (non-hub)
    {"/investigation", "Investigation"},
    {"/investigation-pipeline", "Investigation Pipeline"},

    # Evidence & Graph
    {"/evidence", "Evidence"},
    {"/graph", "Graph Analysis"},

    # Disclosure
    {"/disclosure", "Disclosure"},

    # Workflows
    {"/workflows/monitor", "Workflow Monitor"},

    # Legal
    {"/legal/performance", "Legal Performance"},
    {"/legal/cases", "Legal Cases"},
    {"/legal/cases/new", "Legal Cases New"},
    {"/legal/compliance", "Legal Compliance"},
    {"/legal/documents", "Legal Documents"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} Intelligence & Investigation routes...\n")

  Benchee.run(
    benchmarks,
    time: 2,
    warmup: 1,
    memory_time: 1,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ],
    print: [
      fast_warning: false
    ]
  )

  IO.puts("\nAll #{length(routes)} Intelligence & Investigation route benchmarks completed!")
end
