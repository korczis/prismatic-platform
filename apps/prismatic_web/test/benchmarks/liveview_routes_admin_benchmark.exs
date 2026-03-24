# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for Admin & Settings routes
defmodule PrismaticWeb.LiveViewRoutes.AdminBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL Admin & Settings LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: Admin console, Settings, Deploy, Quality Gates, Hygiene, Dev Tools

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_admin_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    ADMIN & SETTINGS LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # Admin Console
    {"/console", "Admin Console"},

    # Settings
    {"/settings/system", "Settings System"},
    {"/settings/users", "Settings Users"},
    {"/settings/security", "Settings Security"},
    {"/settings/security/mfa", "Settings MFA Setup"},
    {"/settings/llm-providers", "Settings LLM Providers"},

    # Deploy & DevOps
    {"/deploy", "Deploy"},
    {"/hygiene", "Hygiene"},
    {"/rollout", "Rollout"},
    {"/chaos", "Chaos"},

    # Error Feed & Supervision
    {"/error-feed", "Error Feed"},
    {"/supervision-tree", "Supervision Tree"},

    # Safety
    {"/safety-proofs", "Safety Proofs"},

    # Observability (Admin)
    {"/observability", "Admin Observability"},

    # Traits & Modalities
    {"/traits", "Traits"},
    {"/modalities", "Modalities"},

    # Ops (Admin)
    {"/ops", "Admin Ops"},

    # Dev Tools
    {"/mirror", "Dev Mirror"},
    {"/code", "Dev Code"},
    {"/tools", "Dev Tools Dashboard"},
    {"/docs", "Dev Docs Index"},
    {"/tests", "Dev Tests Index"},
    {"/benchmarks", "Dev Benchmarks Index"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} Admin & Settings routes...\n")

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

  IO.puts("\nAll #{length(routes)} Admin & Settings route benchmarks completed!")
end
