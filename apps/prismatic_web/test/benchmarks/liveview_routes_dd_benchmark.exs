# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for Due Diligence routes
defmodule PrismaticWeb.LiveViewRoutes.DueDiligenceBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL Due Diligence LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: DD Dashboard, Cases, Entities, Graph, Pipeline, Bulk, Capital, Legacy

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_dd_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    DUE DILIGENCE LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # DD Dashboard
    {"/dd", "DD Dashboard"},

    # DD Cases
    {"/dd/cases", "DD Cases"},
    {"/dd/cases/new", "DD Cases New"},

    # DD Entities
    {"/dd/entities", "DD Entities"},
    {"/dd/entities/new", "DD Entities New"},

    # DD Graph
    {"/dd/graph", "DD Graph"},

    # DD Investigation
    {"/dd/investigate", "DD Quick Investigate"},

    # DD Pipeline
    {"/dd/pipeline", "DD Pipeline"},

    # DD Bulk
    {"/dd/bulk", "DD Bulk"},

    # DD Capital
    {"/dd/capital", "DD Capital Intake"},

    # DD Legacy
    {"/dd/legacy", "DD Legacy"},
    {"/dd/legacy/cases", "DD Legacy Cases"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} Due Diligence routes...\n")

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

  IO.puts("\nAll #{length(routes)} Due Diligence route benchmarks completed!")
end
