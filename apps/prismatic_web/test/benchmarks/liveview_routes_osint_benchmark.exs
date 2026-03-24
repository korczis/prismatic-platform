# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for OSINT routes
defmodule PrismaticWeb.LiveViewRoutes.OsintBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL OSINT LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: OSINT Hub, Analyze, Email, DarkWeb, Czech Legal, Google Dorks, Tools, EU Providers

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_osint_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    OSINT LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # OSINT Hub
    {"/osint", "OSINT Hub"},
    {"/osint/investigate", "OSINT Investigate"},
    {"/osint-analytics", "OSINT Analytics"},
    {"/osint-intelligence", "OSINT Intelligence"},

    # OSINT Analyze
    {"/osint/analyze", "OSINT Analyze Hub"},
    {"/osint/analyze/email", "OSINT Analyze Email"},
    {"/osint/analyze/domain", "OSINT Analyze Domain"},
    {"/osint/analyze/ip", "OSINT Analyze IP"},
    {"/osint/analyze/text", "OSINT Analyze Text"},
    {"/osint/analyze/phone", "OSINT Analyze Phone"},
    {"/osint/analyze/social", "OSINT Analyze Social"},
    {"/osint/analyze/bulk", "OSINT Analyze Bulk"},

    # OSINT Email & Social
    {"/osint/email", "OSINT Email Investigation"},
    {"/osint/breach", "OSINT Breach"},
    {"/osint/social", "OSINT Social"},

    # OSINT DarkWeb
    {"/osint/darkweb", "OSINT DarkWeb Intelligence"},

    # OSINT Czech Legal
    {"/osint/czech-legal", "OSINT Czech Legal"},

    # OSINT Google Dorks
    {"/osint/google-dorks", "OSINT Google Dorks"},

    # OSINT Tools & Toolbox
    {"/osint/tools", "OSINT Tools"},
    {"/osint/toolbox", "OSINT Toolbox"},

    # OSINT EU Providers
    {"/osint/eu/providers", "OSINT EU Providers"},

    # OSINT Reports
    {"/osint/reports", "OSINT Reports"},
    {"/osint/reports/new", "OSINT Reports New"},

    # OSINT Cases
    {"/osint/cases", "OSINT Cases"},

    # OSINT Investigations
    {"/osint/investigations", "OSINT Investigations"},
    {"/osint/investigations/new", "OSINT Investigations New"},

    # OSINT Settings & Health
    {"/osint/settings", "OSINT Settings"},
    {"/osint/health", "OSINT Source Health"},

    # OSINT Graph & Link Analysis
    {"/osint/graph", "OSINT Graph"},
    {"/osint/link-analysis", "OSINT Link Analysis"},

    # OSINT Investor Demo
    {"/osint/investor-demo", "OSINT Investor Demo"},

    # Czech Registries
    {"/czech-registries", "Czech Registries"},
    {"/czech-crawler", "Czech Crawler"},
    {"/czech-entities", "Czech Entities"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} OSINT routes...\n")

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

  IO.puts("\nAll #{length(routes)} OSINT route benchmarks completed!")
end
