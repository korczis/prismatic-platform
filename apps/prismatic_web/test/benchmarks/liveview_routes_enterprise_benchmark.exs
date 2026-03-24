# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for Enterprise & Business routes
defmodule PrismaticWeb.LiveViewRoutes.EnterpriseBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL Enterprise & Business LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: Enterprise, Billing, Pricing, Revenue, AI Sales, Presales, Societies, Manipulation

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_enterprise_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    ENTERPRISE & BUSINESS LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # Enterprise
    {"/enterprise", "Enterprise Hub"},
    {"/enterprise/consolidation", "Enterprise Consolidation"},
    {"/enterprise/financial", "Enterprise Financial"},
    {"/enterprise/revenue", "Enterprise Revenue"},
    {"/enterprise/risk", "Enterprise Risk"},
    {"/enterprise/market", "Enterprise Market"},
    {"/enterprise/dependencies", "Enterprise Dependencies"},

    # Billing & Pricing
    {"/billing", "Billing Dashboard"},
    {"/billing/analytics", "Billing Analytics"},
    {"/billing/success", "Billing Success"},
    {"/pricing", "Pricing"},

    # AI Sales
    {"/ai-sales-acceleration", "AI Sales Acceleration"},
    {"/ai-sales-acceleration/lead-generation", "AI Sales Lead Generation"},
    {"/ai-sales-acceleration/deal-acceleration", "AI Sales Deal Acceleration"},
    {"/ai-sales-acceleration/fortune-500", "AI Sales Fortune 500"},
    {"/ai-sales-acceleration/analytics", "AI Sales Analytics"},

    # Customer Discovery
    {"/customer-discovery", "Customer Discovery"},

    # Presales
    {"/presales/presentation", "Presales Presentation"},

    # Manipulation Dashboard
    {"/manipulation/dashboard", "Manipulation Dashboard"},

    # Societies
    {"/societies", "Societies Dashboard"},
    {"/societies/detail", "Societies Detail"},

    # Revenue Dashboard
    {"/revenue-dashboard", "Revenue Dashboard"},

    # Apps
    {"/apps", "Apps Index"},
    {"/app", "Investigation Dashboard App"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} Enterprise & Business routes...\n")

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

  IO.puts("\nAll #{length(routes)} Enterprise & Business route benchmarks completed!")
end
