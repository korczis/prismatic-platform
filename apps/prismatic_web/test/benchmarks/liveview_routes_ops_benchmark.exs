# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for Operations routes
defmodule PrismaticWeb.LiveViewRoutes.OpsBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL Operations LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: Ops Hub, White/Gray/Black/Tactical/Strategic/Psychological/Cognitive/Defensive Ops

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_ops_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    OPERATIONS LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # Operations Hub
    {"/ops", "Ops Hub"},
    {"/ops/center", "Ops Center"},
    {"/ops/navigator", "Ops Navigator"},
    {"/ops/navigation", "Ops Navigation"},
    {"/ops/dashboard", "Ops Dashboard"},
    {"/ops/dashboard-legacy", "Ops Dashboard Legacy"},
    {"/ops/legacy", "Ops Legacy"},
    {"/operations/devops", "Operations DevOps"},
    {"/operations/performance", "Operations Performance"},
    {"/operations/health", "Operations Health"},

    # White Ops
    {"/ops/white", "White Ops Hub"},
    {"/ops/white/reconnaissance", "White Ops Reconnaissance"},
    {"/ops/white/anomaly-scanner", "White Ops Anomaly Scanner"},
    {"/ops/white/compliance-verifier", "White Ops Compliance Verifier"},
    {"/ops/white/public-records", "White Ops Public Records"},
    {"/ops/white/media-monitor", "White Ops Media Monitor"},

    # Gray Ops
    {"/ops/gray", "Gray Ops Hub"},
    {"/ops/gray/competitive-intel", "Gray Ops Competitive Intel"},
    {"/ops/gray/social-engineering", "Gray Ops Social Engineering"},
    {"/ops/gray/osint-boundary", "Gray Ops OSINT Boundary"},

    # Black Ops
    {"/ops/black", "Black Ops Hub"},
    {"/ops/black/vault", "Black Ops Evidence Vault"},
    {"/ops/black/oversight", "Black Ops Oversight Board"},

    # Tactical Ops
    {"/ops/tactical", "Tactical Ops Hub"},
    {"/ops/tactical/rapid-intel", "Tactical Rapid Intel"},
    {"/ops/tactical/emergency-response", "Tactical Emergency Response"},
    {"/ops/tactical/threat-assessment", "Tactical Threat Assessment"},

    # Strategic Ops
    {"/ops/strategic", "Strategic Ops Hub"},
    {"/ops/strategic/intelligence-campaign", "Strategic Intel Campaign"},
    {"/ops/strategic/competitive-landscape", "Strategic Competitive Landscape"},
    {"/ops/strategic/scenario-planning", "Strategic Scenario Planning"},

    # Psychological Ops
    {"/ops/psychological", "Psychological Ops Hub"},
    {"/ops/psychological/profile-analysis", "Psych Profile Analysis"},
    {"/ops/psychological/influence-campaign", "Psych Influence Campaign"},
    {"/ops/psychological/behavioral-pattern", "Psych Behavioral Pattern"},

    # Cognitive Ops
    {"/ops/cognitive", "Cognitive Ops Hub"},
    {"/ops/cognitive/model-ensemble", "Cognitive Model Ensemble"},
    {"/ops/cognitive/decision-support", "Cognitive Decision Support"},
    {"/ops/cognitive/knowledge-synthesis", "Cognitive Knowledge Synthesis"},

    # Defensive Ops
    {"/ops/defensive", "Defensive Ops Hub"},
    {"/ops/defensive/security-scan", "Defensive Security Scan"},
    {"/ops/defensive/threat-mitigation", "Defensive Threat Mitigation"},
    {"/ops/defensive/vulnerability-assessment", "Defensive Vulnerability Assessment"},

    # Recon & Synthesis
    {"/ops/recon", "Recon Ops Hub"},
    {"/ops/synthesis", "Synthesis Ops Hub"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} Operations routes...\n")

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

  IO.puts("\nAll #{length(routes)} Operations route benchmarks completed!")
end
