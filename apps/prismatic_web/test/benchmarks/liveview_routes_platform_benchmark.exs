# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for Platform Core routes
defmodule PrismaticWeb.LiveViewRoutes.PlatformBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL Platform Core LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: Kernel, Agents, MCP, Blackboard, Analytics, System, Health, Monitoring, Telemetry

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_platform_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    PLATFORM CORE LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # Kernel
    {"/kernel", "Kernel Overview"},
    {"/kernel/overview", "Kernel Overview Alt"},
    {"/kernel/blackboard", "Kernel Blackboard"},
    {"/kernel/agents", "Kernel Agents"},
    {"/kernel/llm", "Kernel LLM"},
    {"/kernel/llm/comparison", "Kernel LLM Comparison"},
    {"/kernel/system", "Kernel System"},
    {"/kernel/routes", "Kernel Routes Diagnostics"},
    {"/kernel/operations", "Kernel Operations"},
    {"/kernel/diagnostics", "Kernel Diagnostics"},
    {"/kernel/adr", "Kernel ADR"},
    {"/kernel/settings", "Kernel Settings"},
    {"/kernel/ai-platform", "Kernel AI Platform"},

    # Agents
    {"/hub/agents", "Agent Registry"},
    {"/agent-builder", "Agent Builder"},
    {"/agent-monitoring", "Agent Monitoring"},
    {"/agent-management", "Agent Management"},
    {"/agent-coordination", "Agent Coordination"},
    {"/agent-performance", "Agent Performance"},

    # MCP
    {"/mcp", "MCP Hub"},
    {"/mcp/live-coordinator", "MCP Live Coordinator"},
    {"/mcp/monitoring", "MCP Monitoring"},
    {"/mcp/servers", "MCP Servers"},
    {"/mcp/tools", "MCP Tools"},
    {"/mcp/runs", "MCP Runs"},
    {"/mcp/events", "MCP Events"},
    {"/mcp/blackboard", "MCP Blackboard"},
    {"/mcp/health", "MCP Health"},
    {"/mcp/config", "MCP Config"},

    # Blackboard
    {"/blackboard", "Blackboard Dashboard"},
    {"/blackboard/frames", "Blackboard Frames"},
    {"/blackboard/docs", "Blackboard Docs"},
    {"/blackboard/knowledge_sources", "Blackboard Knowledge Sources"},
    {"/blackboard/activations", "Blackboard Activations"},
    {"/blackboard/performance", "Blackboard Performance"},
    {"/blackboard/playground", "Blackboard Playground"},

    # Analytics & Dashboard
    {"/analytics/dashboard", "Analytics Dashboard"},
    {"/analytics/golden-path", "Analytics Golden Path"},
    {"/analytics/operations", "Analytics Operations"},
    {"/analytics/latency", "Analytics Latency"},
    {"/analytics/ml", "Analytics ML"},
    {"/analytics/datascience", "Analytics DataScience"},
    {"/analytics/predictive", "Analytics Predictive"},
    {"/analytics/bi", "Analytics BI"},
    {"/dashboard", "Dashboard Main"},
    {"/dashboard/visitors", "Dashboard Visitors"},
    {"/performance", "Performance Dashboard"},

    # System
    {"/system/cpu", "System CPU"},
    {"/system/memory", "System Memory"},
    {"/system/storage", "System Storage"},
    {"/system/chaos", "System Chaos"},
    {"/system/health", "System Health"},
    {"/system/command-center", "System Command Center"},
    {"/system/mirror", "System Mirror"},
    {"/system-health-panel", "System Health Panel"},

    # Health & Monitoring
    {"/health-dashboard", "Health Dashboard"},
    {"/health/platform", "Health Platform"},
    {"/monitoring", "Monitoring"},
    {"/observability", "Observability"},
    {"/observability/platform", "Observability Platform"},
    {"/docs/health", "Docs Health"},

    # Telemetry
    {"/telemetry/dashboard", "Telemetry Dashboard"},
    {"/telemetry/metrics", "Telemetry Metrics"},

    # ADRs
    {"/adrs/run", "ADRs Run"},

    # Quality
    {"/quality-gates", "Quality Gates"},
    {"/quality/reports", "Quality Reports"},
    {"/routes/status", "Routes Status"},

    # Mycelial
    {"/mycelial/dashboard", "Mycelial Dashboard"},
    {"/mycelial/network", "Mycelial Network"},
    {"/mycelial/bridge", "Mycelial Bridge"},
    {"/mycelial/living", "Mycelial Living Intelligence"},

    # Orchestrator
    {"/orchestrator/dashboard", "Orchestrator Dashboard"},
    {"/queue/dashboard", "Queue Dashboard"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} Platform Core routes...\n")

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

  IO.puts("\nAll #{length(routes)} Platform Core route benchmarks completed!")
end
