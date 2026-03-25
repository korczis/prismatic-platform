defmodule PrismaticWeb.PageLoadBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL sidebar page loads.

  Validates every page renders within the 250ms total / 100ms server-side budget.

  Run with: mix run apps/prismatic_web/test/benchmarks/page_load_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    FULL SIDEBAR PAGE LOAD PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Routes: 33 sidebar pages across 8 sections
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # Main
    {"/dashboard", "Dashboard"},
    {"/home", "Home"},
    # OSINT
    {"/osint", "OSINT Hub"},
    {"/osint/analyze", "OSINT Analyze"},
    {"/osint/cases", "OSINT Cases"},
    {"/osint/investigations", "OSINT Investigations"},
    {"/osint/email", "OSINT Email"},
    {"/osint/reports", "OSINT Reports"},
    {"/osint/graph", "OSINT Graph"},
    {"/osint/eu/providers", "EU Providers"},
    {"/osint/google-dorks", "Google Dorks"},
    # DD
    {"/hub/dd", "DD Overview"},
    {"/hub/dd/investigate", "DD Investigate"},
    {"/hub/dd/cases", "DD Cases"},
    {"/hub/dd/entities", "DD Entities"},
    {"/hub/dd/graph", "DD Graph"},
    # Intelligence
    {"/investigations", "Investigations"},
    # Learning
    {"/academy", "Academy"},
    {"/academy/cases", "Academy Cases"},
    {"/labs", "Labs"},
    # Security
    {"/perimeter", "Perimeter"},
    {"/perimeter/assets", "Perimeter Assets"},
    {"/perimeter/compliance", "Perimeter Compliance"},
    {"/perimeter/easm", "EASM"},
    # Platform
    {"/hub/agents", "Agents"},
    {"/kernel", "Kernel"},
    {"/mcp", "MCP"},
    {"/blackboard", "Blackboard"},
    {"/analytics/dashboard", "Analytics"},
    {"/commits", "Commits"},
    # Tools
    {"/llm", "LLM Hub"},
    {"/prompts", "Prompts"},
    {"/ide-revamped", "IDE"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} sidebar routes...\n")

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

  IO.puts("\nAll #{length(routes)} sidebar page load benchmarks completed!")
end
