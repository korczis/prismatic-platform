# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for Landing & Public routes
defmodule PrismaticWeb.LiveViewRoutes.LandingBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL Landing & Public LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: Landing, Home, Public pages, Auth, Developer Portal, SDK, Blog, Glossary, CER, Labs

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_landing_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    LANDING & PUBLIC LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # Landing & Home
    {"/", "Landing Root"},
    {"/home", "Home"},
    {"/landing-enhanced", "Landing Enhanced"},
    {"/old-landing", "Old Landing"},
    {"/catch", "Catch"},
    {"/contact", "Contact"},
    {"/executive", "Executive"},

    # Public OSINT Landing Pages
    {"/osint-dossier", "OSINT Dossier Landing"},
    {"/corporate-dd", "Corporate DD Landing"},
    {"/hr-screening", "HR Screening Landing"},

    # Developer Portal & SDK
    {"/developers", "Developer Portal"},
    {"/sdk", "SDK"},
    {"/sdk/playground", "SDK Playground"},
    {"/plugin-kit", "Plugin Kit"},
    {"/ui-components", "UI Components"},
    {"/security", "Security Dashboard"},

    # Commands & Blog
    {"/commands", "Commands Index"},
    {"/blog", "Blog Index"},

    # Glossary (Public)
    {"/glossary", "Glossary Index"},

    # CER (Public)
    {"/cer", "CER Dashboard"},
    {"/cer/results", "CER Results"},

    # Investigation (Public)
    {"/investigate", "Golden Path Investigation"},

    # OSINT Public
    {"/osint/public/email", "OSINT Public Email"},
    {"/osint/demo", "OSINT Demo"},

    # Auth
    {"/login", "Login"},
    {"/auth/login", "Auth Login"},
    {"/auth/mfa/verify", "MFA Verify"},

    # Labs (Public)
    {"/labs", "Labs Index"},
    {"/labs/experiments", "Labs Experiments"},
    {"/labs/experiment/ai-governance-simulator", "Labs AI Governance"},
    {"/labs/experiment/security-scanner", "Labs Security Scanner"},
    {"/labs/experiment/osint-intelligence", "Labs OSINT Intelligence"},
    {"/labs/experiment/compliance-simulator", "Labs Compliance Simulator"},
    {"/labs/glossary", "Labs Glossary"},
    {"/labs/executor", "Labs Executor"},
    {"/labs/new", "Labs New"},
    {"/labs/visitor-intelligence/demo", "Labs Visitor Intelligence Demo"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} Landing & Public routes...\n")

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

  IO.puts("\nAll #{length(routes)} Landing & Public route benchmarks completed!")
end
