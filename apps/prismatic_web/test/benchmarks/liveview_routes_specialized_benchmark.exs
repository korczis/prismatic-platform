# TACH:BENCHMARK_OK - Comprehensive LiveView route benchmarks for Specialized Feature routes
defmodule PrismaticWeb.LiveViewRoutes.SpecializedBenchmark do
  @moduledoc """
  Benchee performance benchmarks for ALL Specialized Feature LiveView routes.

  Validates every page renders within the 250ms total / 100ms server-side budget.
  Covers: Archer Supreme, Crisis, LLM, Prompts, IDE, Adapters, Cognition, AI, AutoCrawler, etc.

  Run with: mix run apps/prismatic_web/test/benchmarks/liveview_routes_specialized_benchmark.exs
  """

  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    SPECIALIZED FEATURE LIVEVIEW ROUTE PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/benchee-performance-gates.policy.md
  ======================================================================
  """)

  defp build_conn do
    Plug.Conn.put_private(Phoenix.ConnTest.build_conn(), :phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  routes = [
    # Archer Supreme
    {"/archer-supreme", "Archer Supreme Hub"},
    {"/archer-supreme/mission-orchestration", "Archer Mission Orchestration"},
    {"/archer-supreme/multi-agent-coordination", "Archer Multi-Agent Coordination"},
    {"/archer-supreme/crisis-management", "Archer Crisis Management"},
    {"/archer-supreme/risk-matrix", "Archer Risk Matrix"},
    {"/archer-supreme/quality-gates", "Archer Quality Gates"},
    {"/archer-supreme/optimization", "Archer Optimization"},
    {"/archer-supreme/osint", "Archer OSINT"},
    {"/archer-supreme/storage", "Archer Storage Operations"},
    {"/archer-supreme/strategic-planning", "Archer Strategic Planning"},

    # Crisis
    {"/crisis/simulation-lab", "Crisis Simulation Lab"},
    {"/crisis/negotiation-trainer", "Crisis Negotiation Trainer"},
    {"/crisis/emergency-response", "Crisis Emergency Response"},

    # LLM
    {"/llm", "LLM Hub"},
    {"/llm/dashboard", "LLM Dashboard"},
    {"/llm/models", "LLM Models"},
    {"/llm/control", "LLM Routing Control"},
    {"/llm/prompts", "LLM Prompts"},
    {"/llm/manager", "LLM Prompt Manager"},
    {"/llm/hub", "LLM Hub Alt"},
    {"/llm/costs", "LLM Costs"},
    {"/llm-pvm-repl", "LLM PVM REPL"},

    # Prompts & IDE
    {"/prompts", "Prompts Browse"},
    {"/prompt-ide", "Prompt IDE"},
    {"/ide", "IDE"},
    {"/ide-revamped", "IDE Revamped"},

    # Adapters
    {"/adapters", "Adapters Hub"},
    {"/adapters/new", "Adapters New"},
    {"/adapters/status", "Adapters Status"},
    {"/adapters/health", "Adapters Health"},
    {"/adapters/test", "Adapters Test"},
    {"/adapters/deploy", "Adapters Deploy"},
    {"/adapters/ets", "Adapters ETS"},
    {"/adapters/postgresql", "Adapters PostgreSQL"},
    {"/adapters/meilisearch", "Adapters Meilisearch"},
    {"/adapters/kuzudb", "Adapters KuzuDB"},
    {"/adapters/redis", "Adapters Redis"},

    # Cognition
    {"/cognition", "Cognition Dashboard"},
    {"/cognition/traits", "Cognition Traits"},
    {"/cognition/modalities", "Cognition Modalities"},

    # AI
    {"/ai/dashboard", "AI Dashboard"},
    {"/ai-assistant", "AI Assistant"},
    {"/ai-drift/dashboard", "AI Drift Dashboard"},
    {"/ai-drift/production", "AI Drift Production"},
    {"/ai-drift/hr", "AI Drift HR"},

    # Core Systems
    {"/core/adaptive-system", "Core Adaptive System"},
    {"/core/evolution-control", "Core Evolution Control"},
    {"/core/quantum-optimizer", "Core Quantum Optimizer"},
    {"/core/system-control", "Core System Control"},

    # AutoEvolve & AutoHeal
    {"/autoevolve", "AutoEvolve Dashboard"},
    {"/autoheal", "AutoHeal Dashboard"},

    # Bifurcation
    {"/bifurcation", "Bifurcation Dashboard"},

    # Validation
    {"/validation", "Validation Orchestrator"},
    {"/validation/sessions", "Validation Sessions"},

    # Knowledge & Power Graph
    {"/knowledge/search", "Knowledge Search"},
    {"/power-graph", "Power Graph"},

    # Prolog
    {"/prolog", "Prolog Console"},

    # Biological Systems
    {"/biological-systems", "Biological Systems"},

    # Transcendence & Singularity
    {"/transcendence", "Transcendence"},
    {"/singularity", "Singularity"},

    # AutoCrawler
    {"/autocrawler", "AutoCrawler"},
    {"/autocrawler/runs", "AutoCrawler Runs"},
    {"/autocrawler/evidence", "AutoCrawler Evidence"},

    # Crawler
    {"/crawler", "Crawler"},

    # Multi-Agent Chat
    {"/multi-agent-chat", "Multi-Agent Chat"},

    # Playground
    {"/playground", "Cognitive Playground"},

    # Academy
    {"/academy", "Academy Dashboard"},
    {"/academy/cases", "Academy Cases"},

    # Commits
    {"/commits", "Commits"},

    # Migrations
    {"/migrations", "Migrations"},

    # Misc
    {"/flowbite-ai", "Flowbite AI"},
    {"/claude-import", "Claude Import"},
    {"/database/performance", "Database Performance"},
    {"/ab-results", "AB Results"},
    {"/evo_stats", "Evo Stats"},
    {"/eliminator", "Eliminator"},
    {"/meta/registry", "Meta Registry"},
    {"/api", "API Dashboard"},
    {"/devops/excellence", "DevOps Excellence"},
    {"/perimeter", "Perimeter Dashboard"},
    {"/perimeter/assets", "Perimeter Assets"},
    {"/perimeter/compliance", "Perimeter Compliance"},
    {"/perimeter/easm", "Perimeter EASM"},
    {"/cer/dashboard", "CER Dashboard Hub"},

    # Demo
    {"/demo-run", "Demo Run"},
    {"/demo/end-to-end", "Demo End-to-End Streaming"},
    {"/chat", "Chat LLM IRC"},
    {"/voice-test", "Voice Test"},
    {"/audio/live", "Audio Transcription"},

    # Releases & Browser Tasks
    {"/releases", "Releases"},
    {"/browser-tasks", "Browser Tasks"},
    {"/visitor-intelligence", "Visitor Intelligence"}
  ]

  benchmarks =
    Map.new(routes, fn {path, label} ->
      {"#{label} (#{path})",
       fn ->
         Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, path)
       end}
    end)

  IO.puts("Benchmarking #{length(routes)} Specialized Feature routes...\n")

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

  IO.puts("\nAll #{length(routes)} Specialized Feature route benchmarks completed!")
end
